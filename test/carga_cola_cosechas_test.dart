import 'dart:convert';
import 'dart:io';

import 'package:cafeconecta_aplication/features/recoleccion/cola_cosechas.dart';
import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'restaura mil cosechas y confirma cada ID ante reintentos',
    () async {
      const cantidad = 1000;
      final carpeta = await Directory.systemTemp.createTemp('cafe_carga_');
      addTearDown(() => carpeta.delete(recursive: true));
      const sinRed = 'unavailable';
      final idsServidor = <String>{};
      final avisos = <String>[];
      final reintentos = <String>{};
      var conectado = false;

      ColaCosechas abrir() => ColaCosechas(
        directorio: Future.value(carpeta),
        enviar: (cosecha) async {
          if (!conectado) {
            throw FirebaseException(plugin: 'cloud_firestore', code: sinRed);
          }
          final id = cosecha.id!;
          final nueva = idsServidor.add(id);
          if (nueva && int.parse(id.split('-').last) % 147 == 0) {
            reintentos.add(id);
            // El servidor recibió el registro, pero la respuesta se perdió.
            throw FirebaseException(plugin: 'cloud_firestore', code: sinRed);
          }
        },
        alConfirmar: (id, _) async => avisos.add(id),
      );

      final primera = abrir();
      final fecha = DateTime.utc(2026, 12, 1);
      final registro = Stopwatch()..start();
      try {
        for (var inicio = 0; inicio < cantidad; inicio += 20) {
          await Future.wait([
            for (var i = inicio; i < inicio + 20; i++)
              primera.guardar(
                'cosecha-$i',
                CosechaModel(
                  fincaId: 'finca',
                  fincaNombre: 'Finca de prueba',
                  loteId: 'lote',
                  loteNombre: 'Lote de prueba',
                  trabajadorId: 'trabajador-${i % 50}',
                  trabajadorNombre: 'Trabajador ${i % 50}',
                  kilos: 8.5,
                  fecha: fecha,
                ),
              ),
          ]);
        }
        registro.stop();
        await primera.sincronizar();
        expect(primera.pendientes.length, cantidad);
        expect(idsServidor, isEmpty);
      } finally {
        primera.dispose();
      }

      final restauracion = Stopwatch()..start();
      final restaurada = abrir();
      addTearDown(restaurada.dispose);
      await restaurada.cargar();
      restauracion.stop();
      expect(restaurada.pendientes.length, cantidad);
      expect(
        restaurada.pendientes.fold<double>(0, (suma, c) => suma + c.kilos),
        8500,
      );

      conectado = true;
      final envio = Stopwatch()..start();
      for (
        var vuelta = 0;
        vuelta < 12 && restaurada.pendientes.isNotEmpty;
        vuelta++
      ) {
        await restaurada.sincronizar();
      }
      envio.stop();
      expect(restaurada.errorLocal, isFalse);
      expect(restaurada.pendientes, isEmpty);
      expect(idsServidor.length, cantidad);
      expect(avisos, unorderedEquals(idsServidor));
      expect(reintentos.length, 7);
      expect(await carpeta.list().isEmpty, isTrue);
      debugPrint(
        'CAFE_QA ${jsonEncode({'colaLocal': cantidad, 'registroMs': registro.elapsedMilliseconds, 'restauracionMs': restauracion.elapsedMilliseconds, 'envioSimuladoMs': envio.elapsedMilliseconds, 'respuestasPerdidas': reintentos.length})}',
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
