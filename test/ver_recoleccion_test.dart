import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/panel_resumen_recoleccion.dart';
import 'package:cafeconecta_aplication/features/recoleccion/resumen_recoleccion.dart';
import 'package:cafeconecta_aplication/features/recoleccion/ver_recoleccion_screen.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CosechaModel cosecha(
    String id,
    String nombre,
    double kilos, {
    String finca = 'el-cafetal',
    String lote = 'Loma Alta',
    String? trabajadorId,
    DateTime? fecha,
  }) => CosechaModel(
    id: id,
    fincaId: finca,
    fincaNombre: finca == 'el-cafetal' ? 'El Cafetal' : 'La Esperanza',
    loteId: id,
    loteNombre: lote,
    trabajadorId: trabajadorId ?? nombre.toLowerCase(),
    trabajadorNombre: nombre,
    kilos: kilos,
    fecha: fecha,
  );

  final primero = cosecha(
    '1',
    'Ángela',
    15,
    trabajadorId: 'angela',
    lote: 'El Alto',
    fecha: DateTime.utc(2026, 12, 8, 12),
  );
  final segundo = cosecha(
    '2',
    'Ángela',
    5,
    trabajadorId: 'angela',
    lote: 'La Loma',
    fecha: DateTime.utc(2026, 12, 7, 3),
  );
  final tercero = cosecha(
    '3',
    'Luis',
    11,
    finca: 'la-esperanza',
    lote: 'El Bajo',
  );
  final fincas = [
    for (final (id, nombre) in [
      ('el-cafetal', 'El Cafetal'),
      ('la-esperanza', 'La Esperanza'),
    ])
      FincaModel(
        id: id,
        nombre: nombre,
        departamento: '',
        municipio: '',
        vereda: '',
        altura: 0,
        hectareas: 0,
        creadaEn: DateTime.utc(2026),
      ),
  ];

  test(
    'suma los kilos pendientes por identidad y conserva las fechas de Bogotá',
    () {
      final grupos = agruparRecoleccionPendiente([
        segundo,
        primero,
        tercero,
        cosecha('sin-peso', 'Ángela', double.nan, trabajadorId: 'angela'),
        cosecha('otra-identidad', 'Ángela', 12, trabajadorId: 'otra-angela'),
        cosecha('antiguo-1', 'Mario', 2, trabajadorId: ''),
        cosecha(
          'antiguo-2',
          'Mario',
          3,
          trabajadorId: '',
          finca: 'la-esperanza',
        ),
      ]);
      expect(grupos.map((grupo) => grupo.kilos), [20, 12, 11, 2, 3]);
      expect(grupos.first.registros.map((registro) => registro.id), [
        '1',
        '2',
        'sin-peso',
      ]);
      expect(fechaRecoleccion(segundo.fecha), '6 dic 2026');
    },
  );

  testWidgets(
    'muestra la lista fija y abre el historial del trabajador seleccionado',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContenidoVerRecoleccion(
              fincas: fincas,
              cosechas: [
                primero,
                segundo,
                tercero,
                for (var i = 0; i < 12; i++)
                  cosecha('extra-$i', 'Z trabajador $i', 1),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Kilos pendientes por trabajador'), findsOneWidget);
      expect(find.text('20 kg'), findsOneWidget);
      expect(find.text('11 kg'), findsOneWidget);
      expect(find.text('El Alto'), findsNothing);
      expect(find.text('Historial pendiente'), findsNothing);
      expect(find.byType(ExpansionTile), findsNothing);

      await tester.tap(find.text('Ángela'));
      await tester.pumpAndSettle();
      expect(find.text('Historial pendiente'), findsOneWidget);
      expect(find.text('El Alto'), findsOneWidget);
      expect(find.text('La Loma'), findsOneWidget);
      expect(find.text('El Bajo'), findsNothing);
      expect(find.text('Luis'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ANGELA');
      await tester.pumpAndSettle();
      expect(find.text('Ángela'), findsOneWidget);
      expect(find.text('Luis'), findsNothing);
      expect(find.text('La Loma'), findsOneWidget);

      await tester.tap(find.byTooltip('Borrar búsqueda'));
      await tester.pumpAndSettle();
      final buscador = find.byType(TextField);
      final posicion = tester.getTopLeft(buscador);
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(buscador), posicion);
      expect(find.text('Ángela').hitTestable(), findsNothing);
      tester
          .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
          .onChanged!('la-esperanza');
      await tester.pumpAndSettle();
      expect(find.text('Luis'), findsOneWidget);
      expect(find.text('Ángela'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'actualiza los kilos y retira al trabajador al liquidar su última cosecha',
    (tester) async {
      Future<void> mostrar(List<CosechaModel> cosechas) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContenidoVerRecoleccion(fincas: fincas, cosechas: cosechas),
          ),
        ),
      );
      await mostrar([primero, segundo, tercero]);
      await tester.tap(find.text('Ángela'));
      await tester.pumpAndSettle();
      expect(find.text('20 kg'), findsOneWidget);
      expect(find.text('El Alto'), findsOneWidget);

      await mostrar([segundo, tercero]);
      await tester.pumpAndSettle();
      expect(find.text('20 kg'), findsNothing);
      expect(find.textContaining('5 kg'), findsNWidgets(2));
      expect(find.text('El Alto'), findsNothing);
      expect(find.text('La Loma'), findsOneWidget);

      await mostrar([tercero]);
      await tester.pumpAndSettle();
      expect(find.text('Ángela'), findsNothing);
      expect(find.text('Historial pendiente'), findsNothing);
      expect(find.text('Luis'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
