import 'dart:convert';
import 'dart:developer' as developer;

import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/recoleccion_service.dart';
import 'package:cafeconecta_aplication/features/recoleccion/resumen_recoleccion.dart';
import 'package:cafeconecta_aplication/features/recoleccion/ver_recoleccion_screen.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const proyecto = 'demo-cafeconecta-qa';
const host = String.fromEnvironment('FIREBASE_EMULATOR_HOST');

CosechaModel muestra(int indice, int trabajador) => CosechaModel(
  id: 'cosecha-$indice',
  fincaId: 'cafetal',
  fincaNombre: 'Finca de prueba',
  loteId: 'loma',
  loteNombre: 'La Loma',
  trabajadorId: 'trabajador-$trabajador',
  trabajadorNombre: 'Trabajador $trabajador',
  kilos: 10.5,
  fecha: DateTime.utc(2026, 12, 1).subtract(Duration(hours: indice)),
);

Map<String, num> tiempos(List<int> micros) {
  final ordenados = [...micros]..sort();
  double percentil(double fraccion) =>
      ordenados[(ordenados.length * fraccion).ceil() - 1] / 1000;
  return {
    'muestras': ordenados.length,
    'p50Ms': percentil(.50),
    'p95Ms': percentil(.95),
    'maxMs': ordenados.last / 1000,
  };
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'audita datos, desplazamiento y carga local de Firestore',
    (tester) async {
      // El proyecto ficticio y los hosts de loopback son obligatorios.
      expect(host, anyOf('127.0.0.1', '10.0.2.2'));
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          appId: '1:100000000001:android:0123456789abcdef',
          messagingSenderId: '100000000001',
          projectId: proyecto,
        ),
      );
      expect(Firebase.app().options.projectId, proyecto);
      final auth = FirebaseAuth.instance;
      final db = FirebaseFirestore.instance;
      await auth.useAuthEmulator(host, 9099, automaticHostMapping: false);
      db.useFirestoreEmulator(host, 8080, automaticHostMapping: false);

      final metricas = <String, Object>{};
      void medir(String nombre, Object datos) {
        metricas[nombre] = datos;
        developer.log(jsonEncode({nombre: datos}), name: 'CAFE_QA');
        debugPrint('CAFE_QA ${jsonEncode({nombre: datos})}');
      }

      for (final cantidad in [1000, 10000, 50000]) {
        final registros = [
          for (var i = 0; i < cantidad; i++) muestra(i, i % 200),
        ];
        expect(agruparRecoleccionPendiente(registros).length, 200);
        final duraciones = <int>[];
        for (var i = 0; i < 12; i++) {
          final reloj = Stopwatch()..start();
          final grupos = agruparRecoleccionPendiente(registros);
          duraciones.add(reloj.elapsedMicroseconds);
          expect(grupos.length, 200);
        }
        medir('agrupar_$cantidad', tiempos(duraciones));
      }

      final finca = FincaModel(
        id: 'cafetal',
        nombre: 'Finca de prueba',
        departamento: '',
        municipio: '',
        vereda: '',
        altura: 0,
        hectareas: 0,
        creadaEn: DateTime.utc(2026),
      );
      final registros = [for (var i = 0; i < 10000; i++) muestra(i, i % 200)];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContenidoVerRecoleccion(fincas: [finca], cosechas: registros),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kilos pendientes por trabajador'), findsOneWidget);

      final fotogramas = <FrameTiming>[];
      void registrar(List<FrameTiming> nuevos) => fotogramas.addAll(nuevos);
      SchedulerBinding.instance.addTimingsCallback(registrar);
      try {
        for (var i = 0; i < 5; i++) {
          await tester.fling(
            find.byType(Scrollable).last,
            Offset(0, i.isEven ? -420 : 420),
            2200,
          );
          await tester.pumpAndSettle();
        }
        await Future<void>.delayed(const Duration(seconds: 2));
      } finally {
        SchedulerBinding.instance.removeTimingsCallback(registrar);
      }
      if (fotogramas.isNotEmpty) {
        medir('interfaz_historial', {
          'build': tiempos([
            for (final frame in fotogramas) frame.buildDuration.inMicroseconds,
          ]),
          'raster': tiempos([
            for (final frame in fotogramas) frame.rasterDuration.inMicroseconds,
          ]),
          'framesSobre16_7ms':
              fotogramas
                  .where(
                    (f) =>
                        f.buildDuration.inMicroseconds > 16667 ||
                        f.rasterDuration.inMicroseconds > 16667,
                  )
                  .length,
        });
      } else {
        medir('interfaz_historial', {'muestras': 0});
      }
      await tester.pumpWidget(const SizedBox.shrink());

      final usuario =
          (await auth.createUserWithEmailAndPassword(
            email:
                'auditoria-${DateTime.now().microsecondsSinceEpoch}@example.test',
            password: 'UnaClaveDeLaboratorio123',
          )).user!;
      addTearDown(auth.signOut);
      final cuenta = db.collection('usuarios').doc(usuario.uid);
      final fincaDb = cuenta.collection('fincas').doc('cafetal');
      final trabajadores = cuenta.collection('trabajadores');
      final lote = fincaDb.collection('lotes').doc('loma');
      await fincaDb.set({'nombre': 'Finca de prueba'});
      await lote.set({'nombre': 'La Loma'});
      final batch = db.batch();
      for (var i = 0; i < 24; i++) {
        batch.set(trabajadores.doc('trabajador-$i'), {'fincaId': fincaDb.id});
      }
      await batch.commit();
      final cosechas = cuenta.collection('cosechas');
      final consulta = cosechas.where('fincaId', isEqualTo: fincaDb.id);
      const servidor = GetOptions(source: Source.server);
      const servicio = RecoleccionService();
      var secuencia = 0;
      var confirmadas = 0;

      for (final (nombre, operaciones, concurrencia, mismoTrabajador) in [
        ('control', 24, 1, false),
        ('carga_repartida', 96, 12, false),
        ('estres_mismo_trabajador', 72, 24, true),
      ]) {
        final reloj = Stopwatch()..start();
        final exitos = <int>[];
        final fallos = <String, int>{};
        for (var inicio = 0; inicio < operaciones; inicio += concurrencia) {
          final lote = List.generate(concurrencia, (_) => secuencia++);
          await Future.wait(
            lote.map((i) async {
              final operacion = Stopwatch()..start();
              try {
                await servicio.guardarCosecha(
                  muestra(i, mismoTrabajador ? 0 : i % 24),
                );
                exitos.add(operacion.elapsedMicroseconds);
              } on FirebaseException catch (error) {
                fallos.update(
                  error.code,
                  (cantidad) => cantidad + 1,
                  ifAbsent: () => 1,
                );
              }
            }),
          );
        }
        reloj.stop();
        confirmadas += exitos.length;
        final guardadas = (await consulta.get(servidor)).docs;
        medir(nombre, {
          'solicitadas': operaciones,
          'concurrencia': concurrencia,
          'confirmadas': exitos.length,
          'errores': fallos,
          'duracionMs': reloj.elapsedMilliseconds,
          if (exitos.isNotEmpty) 'latenciaExitos': tiempos(exitos),
          'registrosAcumulados': guardadas.length,
        });
        expect(
          guardadas.length,
          confirmadas,
          reason: 'Conteo después de $nombre',
        );
        if (!mismoTrabajador) expect(fallos, isEmpty);
      }
      final guardadas = (await consulta.get(servidor)).docs;
      final kilos = guardadas.fold<double>(
        0,
        (total, doc) => total + (doc.data()['kilos'] as num),
      );
      expect(kilos, confirmadas * 10.5);
      final todos = await cosechas.get(servidor);
      expect(
        todos.docs.length,
        confirmadas * 2,
        reason: 'Una cosecha y su recibo por alta',
      );
      medir('integridad', {'registros': guardadas.length, 'kilos': kilos});
      binding.reportData = metricas;
    },
    timeout: const Timeout(Duration(minutes: 9)),
  );
}
