import 'package:cafeconecta_aplication/features/liquidacion/deudas_trabajador.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidaciones_service.dart';
import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/recoleccion_service.dart';
import 'package:cafeconecta_aplication/features/sincronizacion/operaciones_finca.dart';
import 'package:cafeconecta_aplication/features/ventas/ventas_model.dart';
import 'package:cafeconecta_aplication/features/ventas/ventas_service.dart';
import 'package:cafeconecta_aplication/firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'restaura una venta y un pago offline, avisa y confirma ambos una vez',
    (_) async {
      const host = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
      if (host.isEmpty) {
        fail('Configura FIREBASE_EMULATOR_HOST para usar Firebase local.');
      }
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final auth = FirebaseAuth.instance;
      final db = FirebaseFirestore.instance;
      await auth.useAuthEmulator(host, 9099);
      db.useFirestoreEmulator(host, 18080);
      Future<void> red(String estado) async {
        expect(
          (await http.post(Uri.http('$host:18081', '/$estado'))).statusCode,
          204,
        );
      }

      await red('conectar');
      final clave = DateTime.now().microsecondsSinceEpoch;
      final acceso = await auth.createUserWithEmailAndPassword(
        email: 'operaciones-$clave@example.test',
        password: 'clave-de-prueba',
      );
      final uid = acceso.user!.uid;
      final cuenta = db.collection('usuarios').doc(uid);
      final finca = cuenta.collection('fincas').doc('finca');
      final trabajador = cuenta.collection('trabajadores').doc('ana');
      final lote = finca.collection('lotes').doc('norte');
      const servidor = GetOptions(source: Source.server);
      final fecha = DateTime.now().toUtc();
      final deuda = CuentaDeudas(2, [
        DeudaTrabajador(
          id: 'adelanto',
          tipo: TipoDeuda.adelanto,
          concepto: 'Adelanto',
          fecha: fecha,
          montoCentavos: 500000,
          saldoCentavos: 500000,
        ),
      ]);
      await cuenta.set({'nombre': 'Prueba'});
      await finca.set({'nombre': 'La Vega'});
      await lote.set({'nombre': 'Norte'});
      await trabajador.set({
        'fincaId': finca.id,
        'nombre': 'Ana',
        campoCuentaDeudas: deuda.toMap(),
      });

      final avisos = <String>[];
      OperacionesFinca abrir(RecoleccionService recoleccion) =>
          OperacionesFinca(
            uid,
            recoleccion.cola,
            (_, _) {},
            solicitarPermiso: () async => true,
            mostrarAviso: (_, titulo, _) async {
              avisos.add(titulo);
              return true;
            },
          );

      await red('desconectar');
      final recoleccion = RecoleccionService.paraSesion(uid);
      final inicial = abrir(recoleccion);
      await recoleccion.guardarCosecha(
        CosechaModel(
          fincaId: finca.id,
          fincaNombre: 'La Vega',
          loteId: lote.id,
          loteNombre: 'Norte',
          trabajadorId: trabajador.id,
          trabajadorNombre: 'Ana',
          kilos: 12.5,
          fecha: fecha,
        ),
      );
      final cosechaId = recoleccion.cola!.pendientes.single.id!;
      await inicial.guardarVenta(
        VentaModel(
          fincaId: finca.id,
          fincaNombre: 'La Vega',
          vendedor: 'Lucía',
          items: const [
            ItemVenta(
              tipoCafe: 'Pergamino',
              latas: 2.5,
              precioPorLata: 20000,
              estadoCafe: EstadoCafeVenta.seco,
            ),
          ],
          totalLatas: 2.5,
          totalPagar: 50000,
          fecha: fecha,
        ),
      );
      final plan = deuda.calcular(2500000);
      await inicial.guardarLiquidacion(
        Liquidacion(
          trabajadorId: trabajador.id,
          trabajador: 'Ana',
          fincaId: finca.id,
          finca: 'La Vega',
          fecha: fecha,
          kilos: 12.5,
          precio: 2000,
          total: plan.neto / 100,
          bruto: plan.bruto / 100,
          descontado: plan.descontado / 100,
          saldoDeuda: plan.cuenta.saldo / 100,
          descuentos: plan.descuentos,
          registros: 1,
          recolecciones: [
            RecoleccionLiquidacion(
              id: cosechaId,
              lote: 'Norte',
              fecha: fecha,
              kilos: 12.5,
            ),
          ],
        ),
        deuda.revision,
        {cosechaId},
      );
      await inicial.cola.sincronizar();
      await recoleccion.cola!.sincronizar();
      expect(inicial.cola.pendientes.length, 2);
      expect(avisos, isEmpty);
      inicial.dispose();
      recoleccion.cola!.dispose();

      final recoleccionRestaurada = RecoleccionService.paraSesion(uid);
      final restaurada = abrir(recoleccionRestaurada);
      addTearDown(restaurada.dispose);
      addTearDown(recoleccionRestaurada.cola!.dispose);
      await restaurada.cola.sincronizar();
      final venta =
          restaurada.cola.pendientes.whereType<VentaPendiente>().single;
      final pago =
          restaurada.cola.pendientes.whereType<LiquidacionPendiente>().single;
      await red('conectar');
      for (
        var intento = 0;
        intento < 60 && restaurada.cola.pendientes.isNotEmpty;
        intento++
      ) {
        for (final pendiente in restaurada.cola.pendientes) {
          expect(restaurada.cola.rechazo(pendiente.id), isNull);
        }
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      expect(restaurada.cola.pendientes, isEmpty);
      expect(avisos.first, 'Conexión disponible');
      expect(
        avisos.skip(1),
        unorderedEquals(['Venta sincronizada', 'Liquidación confirmada']),
      );

      await VentaService.sincronizarVenta(uid, venta.id, venta.venta);
      await LiquidacionesService.sincronizar(
        uid,
        pago.liquidacion,
        revisionDeudas: pago.revisionDeudas,
        recoleccionesLocales: pago.recoleccionesLocales,
      );
      final ventas = await cuenta
          .collection('ventas')
          .where('fincaId', isEqualTo: finca.id)
          .get(servidor);
      expect(ventas.docs.single.id, venta.id);
      final pagos = await cuenta.collection('liquidaciones').get(servidor);
      expect(pagos.docs.single.id, pago.id);
      final confirmado = Liquidacion.fromMap(pago.id, pagos.docs.single.data());
      expect(confirmado.total, 20000);
      expect(confirmado.recolecciones.single.registradaEn, isNotNull);
      expect(
        (await cuenta
            .collection('cosechas')
            .doc(cosechaId)
            .get(servidor)).exists,
        isFalse,
      );
      expect(
        CuentaDeudas.deTrabajador(
          (await trabajador.get(servidor)).data(),
        ).saldo,
        0,
      );
      await auth.signOut();
    },
  );
}
