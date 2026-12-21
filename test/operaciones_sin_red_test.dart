import 'dart:async';
import 'dart:io';

import 'package:cafeconecta_aplication/core/cola_sincronizacion.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion.dart';
import 'package:cafeconecta_aplication/features/sincronizacion/operaciones_finca.dart';
import 'package:cafeconecta_aplication/features/ventas/ventas_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const venta = VentaPendiente(
    'venta',
    VentaModel(
      fincaId: 'finca',
      fincaNombre: 'La Vega',
      vendedor: 'Lucía',
      items: [
        ItemVenta(
          tipoCafe: 'Pergamino',
          latas: 2.5,
          precioPorLata: 20000,
          estadoCafe: EstadoCafeVenta.seco,
        ),
      ],
      totalLatas: 2.5,
      totalPagar: 50000,
      fecha: null,
    ),
  );
  final liquidacion = LiquidacionPendiente(
    'pago',
    Liquidacion(
      trabajadorId: 'ana',
      trabajador: 'Ana',
      fincaId: 'finca',
      finca: 'La Vega',
      fecha: DateTime.utc(2026, 12, 20),
      kilos: 25,
      precio: 2000,
      total: 50000,
      registros: 1,
      recolecciones: const [
        RecoleccionLiquidacion(
          id: 'cosecha-local',
          lote: 'Norte',
          fecha: null,
          kilos: 25,
        ),
      ],
    ),
    3,
    {'cosecha-local'},
  );

  test(
    'restaura ambos registros y avisa de la conexión antes de confirmar',
    () async {
      final carpeta = await Directory.systemTemp.createTemp(
        'operaciones_finca_',
      );
      addTearDown(() => carpeta.delete(recursive: true));
      var hayConexion = false;
      var avisoConexion = false;
      final avisos = <String>[];
      final procesadas = <String, OperacionFinca>{};
      final confirmado = Completer<void>();

      ColaSincronizacion<OperacionFinca> abrir() {
        return ColaSincronizacion<OperacionFinca>(
          directorio: Future.value(carpeta),
          codificar: (registro) => registro.toMap(),
          decodificar: OperacionFinca.fromMap,
          validarAlta: evitarLiquidacionDuplicada,
          intervalo: const Duration(milliseconds: 15),
          antesDeEnviar: (restauradas) async {
            if (!hayConexion) return false;
            if (!avisoConexion) {
              expect(restauradas, isTrue);
              avisos.add('conexión');
              avisoConexion = true;
            }
            return true;
          },
          enviar:
              (id, registro) async =>
                  procesadas.putIfAbsent(id, () => registro),
          alConfirmar: (id, registro) async => avisos.add(id),
        );
      }

      final inicial = abrir();
      await inicial.guardar('venta', venta);
      await inicial.guardar('pago', liquidacion);
      await expectLater(
        inicial.guardar('otro-pago', liquidacion),
        throwsA(isA<RechazoSincronizacion>()),
      );
      await inicial.sincronizar();
      expect(avisos, isEmpty);
      inicial.dispose();

      final restaurada = abrir();
      addTearDown(restaurada.dispose);
      await restaurada.sincronizar();
      expect(restaurada.pendientes.length, 2);
      restaurada.addListener(() {
        if (restaurada.pendientes.isEmpty && !confirmado.isCompleted) {
          confirmado.complete();
        }
      });
      hayConexion = true;
      await confirmado.future.timeout(const Duration(seconds: 3));
      expect(avisos.first, 'conexión');
      expect(avisos.skip(1), unorderedEquals(['venta', 'pago']));
      expect(
        (procesadas['venta'] as VentaPendiente).venta.items.single.estadoCafe,
        EstadoCafeVenta.seco,
      );
      final pago = procesadas['pago'] as LiquidacionPendiente;
      expect(pago.revisionDeudas, 3);
      expect(pago.recoleccionesLocales, {'cosecha-local'});
      expect(pago.liquidacion.total, 50000);
      await restaurada.sincronizar();
      expect(avisos.length, 3);
    },
  );

  test(
    'un pago rechazado sigue visible tras reabrir y se puede descartar',
    () async {
      final carpeta = await Directory.systemTemp.createTemp('pago_rechazado_');
      addTearDown(() => carpeta.delete(recursive: true));
      var intentos = 0;
      final motivos = <String>[];
      ColaSincronizacion<OperacionFinca> abrir() =>
          ColaSincronizacion<OperacionFinca>(
            directorio: Future.value(carpeta),
            codificar: (registro) => registro.toMap(),
            decodificar: OperacionFinca.fromMap,
            enviar: (_, _) async {
              intentos++;
              throw const RechazoSincronizacion('Las deudas cambiaron.');
            },
            alRechazar: (_, _, motivo) async => motivos.add(motivo),
          );

      final inicial = abrir();
      await inicial.guardar('pago', liquidacion);
      await inicial.sincronizar();
      expect(motivos, ['Las deudas cambiaron.']);
      inicial.dispose();

      final restaurada = abrir();
      addTearDown(restaurada.dispose);
      await restaurada.sincronizar();
      expect(intentos, 1);
      expect(restaurada.rechazo('pago'), 'Las deudas cambiaron.');
      await restaurada.descartarRechazada('pago');
      expect(restaurada.pendientes, isEmpty);
    },
  );
}
