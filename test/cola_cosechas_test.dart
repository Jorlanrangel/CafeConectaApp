import 'dart:io';

import 'package:cafeconecta_aplication/features/recoleccion/cola_cosechas.dart';
import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/cosechas_pendientes_panel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CosechaModel _cosecha(double kilos) => CosechaModel(
  fincaId: 'finca',
  fincaNombre: 'La Vega',
  loteId: 'lote',
  loteNombre: 'Norte',
  trabajadorId: 'ana',
  trabajadorNombre: 'Ana',
  kilos: kilos,
  fecha: DateTime(2026, 12, 20),
);

void main() {
  test(
    'restaura en disco y conserva el ID incluso si se pierde la confirmación',
    () async {
      final directorio = await Directory.systemTemp.createTemp('cosechas_');
      addTearDown(() => directorio.delete(recursive: true));
      var hayRed = false;
      var perderConfirmacion = false;
      CosechaModel? recibido;
      final confirmadas = <String>{};
      final intentos = <String>[];
      final avisos = <(String, double)>[];
      var altas = 0;

      ColaCosechas abrir() => ColaCosechas(
        directorio: Future.value(directorio),
        alConfirmar: (id, cosecha) async => avisos.add((id, cosecha.kilos)),
        enviar: (cosecha) async {
          final id = cosecha.id!;
          intentos.add(id);
          if (hayRed) {
            if (confirmadas.add(id)) altas++;
            recibido = cosecha;
            if (!perderConfirmacion) return;
          }
          throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'unavailable',
          );
        },
      );

      final primera = abrir();
      await primera.guardar('estable', _cosecha(15.5));
      await primera.sincronizar();
      expect(primera.pendientes.single.kilos, 15.5);
      expect(avisos, isEmpty);
      primera.dispose();

      final segunda = abrir();
      await segunda.sincronizar();
      expect(segunda.pendientes.single.trabajadorNombre, 'Ana');
      expect(altas, 0);
      hayRed = true;
      perderConfirmacion = true;
      await segunda.sincronizar();
      expect(altas, 1);
      expect(segunda.pendientes.single.id, 'estable');
      expect(avisos, isEmpty);
      segunda.dispose();

      perderConfirmacion = false;
      final tercera = abrir();
      await tercera.sincronizar();
      expect(altas, 1);
      expect(intentos, everyElement('estable'));
      expect(recibido!.fecha, DateTime(2026, 12, 20));
      expect(tercera.pendientes, isEmpty);
      tercera.dispose();

      final cuarta = abrir();
      final intentosConfirmados = intentos.length;
      await cuarta.sincronizar();
      expect(intentos.length, intentosConfirmados);
      expect(cuarta.pendientes, isEmpty);
      expect(avisos, [('estable', 15.5)]);
      cuarta.dispose();
    },
  );

  testWidgets('la barra muestra el total pendiente y se oculta al confirmar', (
    tester,
  ) async {
    var hayRed = false;
    final directorio =
        (await tester.runAsync(
          () => Directory.systemTemp.createTemp('barra_cosechas_'),
        ))!;
    final cola =
        (await tester.runAsync(() async {
          final cola = ColaCosechas(
            directorio: Future.value(directorio),
            enviar: (_) async {
              if (!hayRed) {
                throw FirebaseException(
                  plugin: 'cloud_firestore',
                  code: 'unavailable',
                );
              }
            },
          );
          await cola.guardar('uno', _cosecha(15.5));
          await cola.guardar('dos', _cosecha(5));
          await cola.sincronizar();
          return cola;
        }))!;
    addTearDown(() async {
      cola.dispose();
      await directorio.delete(recursive: true);
    });
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: CosechasPendientesPanel(cola: cola))),
    );

    final barra = find.text('Recolecciones pendientes');
    expect(find.textContaining('2 registros · 20,5 kg'), findsOneWidget);
    await tester.tap(barra);
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsNWidgets(2));
    expect(find.textContaining('15,5 kg'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    hayRed = true;
    await tester.runAsync(cola.sincronizar);
    await tester.pumpAndSettle();
    expect(barra, findsNothing);
  });
}
