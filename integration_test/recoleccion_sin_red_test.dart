import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/recoleccion_service.dart';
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
    'Android reabre la cola sin red y Firestore confirma una sola vez',
    (tester) async {
      const host = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
      if (host.isEmpty) {
        fail(
          'Configura FIREBASE_EMULATOR_HOST para usar Auth y Firestore locales.',
        );
      }
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final auth = FirebaseAuth.instance;
      final db = FirebaseFirestore.instance;
      final control = '$host:18081';
      final fase = (await http.get(Uri.http(control, '/fase'))).body;
      await auth.useAuthEmulator(host, 9099);
      db.useFirestoreEmulator(host, 18080);
      Future<void> cambiarRed(String estado) async {
        final respuesta = await http.post(Uri.http(control, '/$estado'));
        expect(respuesta.statusCode, 204);
      }

      await cambiarRed(fase == 'reabrir' ? 'desconectar' : 'conectar');
      final User? usuario;
      if (fase == 'reabrir') {
        usuario = await auth.authStateChanges().first;
        expect(
          usuario,
          isNotNull,
          reason: 'La sesión debe sobrevivir al cierre.',
        );
      } else {
        final clave = DateTime.now().microsecondsSinceEpoch;
        final sesion = await auth.createUserWithEmailAndPassword(
          email: 'offline-$clave@example.test',
          password: 'clave-de-prueba',
        );
        usuario = sesion.user;
      }
      final uid = usuario!.uid;
      final cuenta = db.collection('usuarios').doc(uid);
      final finca = cuenta.collection('fincas').doc('finca');
      final trabajador = cuenta.collection('trabajadores').doc('trabajador');
      final lote = finca.collection('lotes').doc('lote');
      final registros = cuenta.collection('cosechas');
      final consulta = registros.where('fincaId', isEqualTo: finca.id);
      const servidor = GetOptions(source: Source.server);
      String? idGuardado;
      if (fase != 'reabrir') {
        await finca.set({'nombre': 'La Vega'});
        await lote.set({'nombre': 'Norte'});
        await trabajador.set({'fincaId': finca.id, 'nombre': 'Ana'});

        await cambiarRed('desconectar');
        final primera = RecoleccionService.paraSesion(uid);
        await primera.guardarCosecha(
          CosechaModel(
            fincaId: finca.id,
            fincaNombre: 'La Vega',
            loteId: lote.id,
            loteNombre: 'Norte',
            trabajadorId: trabajador.id,
            trabajadorNombre: 'Ana',
            kilos: 18.5,
            fecha: DateTime.now(),
          ),
        );
        idGuardado = primera.cola!.pendientes.single.id!;
        await primera.cola!.sincronizar();
        expect(primera.cola!.pendientes.single.id, idGuardado);
        primera.cola!.dispose();
        if (fase == 'guardar') return;
      }

      final segunda = RecoleccionService.paraSesion(uid);
      addTearDown(segunda.cola!.dispose);
      await segunda.cola!.sincronizar();
      final recuperada = segunda.cola!.pendientes.single;
      final id = recuperada.id!;
      if (idGuardado != null) expect(id, idGuardado);
      expect(recuperada.kilos, 18.5);
      await cambiarRed('conectar');
      // El temporizador de la app reintenta mientras el canal gRPC se recupera.
      for (
        var intento = 0;
        intento < 35 && segunda.cola!.pendientes.isNotEmpty;
        intento++
      ) {
        expect(segunda.cola!.rechazo(id), isNull);
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      expect(segunda.cola!.pendientes, isEmpty);
      final guardadas = (await consulta.get(servidor)).docs;
      expect(guardadas.single.id, id);
      expect(guardadas.single.data()['kilos'], 18.5);

      await segunda.cola!.guardar(id, recuperada);
      await segunda.cola!.sincronizar();
      expect((await consulta.get(servidor)).docs.single.id, id);
      expect((await trabajador.get(servidor)).data()!['revisionCosechas'], 1);

      await registros.doc(id).delete();
      await segunda.cola!.guardar(id, recuperada);
      await segunda.cola!.sincronizar();
      expect((await consulta.get(servidor)).docs, isEmpty);
      expect(segunda.cola!.pendientes, isEmpty);
      await auth.signOut();
    },
  );
}
