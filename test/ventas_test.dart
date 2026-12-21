import 'package:cafeconecta_aplication/features/ventas/historial_ventas_tab.dart';
import 'package:cafeconecta_aplication/features/ventas/panel_resumen_ventas.dart';
import 'package:cafeconecta_aplication/features/ventas/registrar_venta_tab.dart';
import 'package:cafeconecta_aplication/features/ventas/resumen_ventas.dart';
import 'package:cafeconecta_aplication/features/ventas/ventas_model.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final diciembre = DateTime(2026, 12, 4);
  FincaModel finca(String id, String nombre) => FincaModel(
    id: id,
    nombre: nombre,
    departamento: 'Caldas',
    municipio: 'Manizales',
    vereda: '',
    altura: 0,
    hectareas: 0,
    creadaEn: diciembre,
  );

  VentaModel venta(
    String comprador,
    double latas,
    double precio, {
    DateTime? fecha,
    String fincaId = 'norte',
  }) => VentaModel(
    fincaId: fincaId,
    fincaNombre: fincaId == 'norte' ? 'El Norte' : 'El Sur',
    vendedor: comprador,
    items: [
      ItemVenta(tipoCafe: 'Café Bueno', latas: latas, precioPorLata: precio),
    ],
    totalLatas: latas,
    totalPagar: precio * latas,
    fecha: fecha,
  );

  test('el comprador principal se agrupa por nombre y se ordena por latas', () {
    final ventas = [
      venta('José Peña', 5, 40, fecha: diciembre),
      venta(' JOSE   PEÑA ', 7, 50, fecha: diciembre),
      venta('Lucía', 11, 100, fecha: diciembre),
      venta('', 20, 10),
    ];
    final resumen = ResumenVentas.calcular(
      ventas,
      periodo: PeriodoVentas.todo,
      hoy: DateTime(2026, 12, 7),
    );
    expect(resumen.mejorComprador, (
      nombre: 'José Peña',
      latas: 12.0,
      monto: 550.0,
      ventas: 2,
    ));
    expect(resumen.monto, 1850);
    expect(resumen.cantidad, 4);
    expect(resumen.porTipo.single.latas, 43);
    expect(resumen.precioPromedio, closeTo(1850 / 43, 0.001));
    expect(resumen.evolucion.last.monto, 1650);
  });

  test('una venta anterior sigue usando el campo vendedor como comprador', () {
    final venta = VentaModel.fromMap({
      'vendedor': 'Lucía',
      'fincaId': 'norte',
      'totalLatas': 8,
      'totalPagar': 1200,
      'fecha': '2026-12-04T08:00:00',
    }, 'venta-anterior');
    expect(venta.comprador, 'Lucía');
    expect(venta.items, isEmpty);
    expect(venta.totalLatas, 8);
    expect(venta.toMap()['vendedor'], 'Lucía');
    expect(
      PeriodoVentas.mes.incluye(venta.fecha, DateTime(2026, 12, 7)),
      isTrue,
    );
    expect(PeriodoVentas.mes.incluye(null, diciembre), isFalse);
  });

  test('cada producto conserva su estado y admite ventas anteriores', () {
    final venta = VentaModel.fromMap({
      'items': [
        {
          'tipoCafe': 'Café Bueno',
          'latas': 2,
          'precioPorLata': 2000,
          'estadoCafe': 'seco',
        },
        {
          'tipoCafe': 'Café Bueno',
          'latas': 3,
          'precioPorLata': 1500,
          'estadoCafe': 'verde',
        },
        {'tipoCafe': 'Pasilla', 'latas': 1, 'precioPorLata': 500},
      ],
    }, 'venta-mixta');
    final recuperada = VentaModel.fromMap(venta.toMap(), 'venta-mixta');
    expect(recuperada.items.map((item) => item.estadoCafe), [
      EstadoCafeVenta.seco,
      EstadoCafeVenta.verde,
      null,
    ]);
    expect(recuperada.totalPagar, 9000);
  });

  testWidgets('el filtro por finca actualiza el comprador principal', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContenidoHistorialVentas(
            ventas: [
              venta('Sandra', 8, 100, fecha: diciembre),
              venta('Lucía', 12, 100, fecha: diciembre, fincaId: 'sur'),
            ],
            fincas: [finca('norte', 'El Norte'), finca('sur', 'El Sur')],
          ),
        ),
      ),
    );
    ResumenVentas resumen() =>
        tester
            .widget<PanelResumenVentas>(find.byType(PanelResumenVentas))
            .resumen;
    expect(resumen().mejorComprador?.nombre, 'Lucía');

    tester
        .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
        .onChanged!('norte');
    await tester.pumpAndSettle();
    expect(resumen().mejorComprador?.nombre, 'Sandra');
    expect(resumen().cantidad, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registra varias latas decimales con el precio introducido', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 680);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    VentaModel? guardada;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RegistrarVentaTab(
            fincas: AsyncSnapshot.withData(ConnectionState.active, [
              finca('norte', 'El Norte'),
            ]),
            reintentarFincas: () {},
            guardar: (venta) async {
              guardada = venta;
            },
          ),
        ),
      ),
    );

    final selectores = find.byType(DropdownButton<String>);
    tester.widget<DropdownButton<String>>(selectores.first).onChanged!('norte');
    await tester.pump();
    tester.widget<DropdownButton<String>>(selectores.last).onChanged!(
      'Café Bueno',
    );
    await tester.pump();

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'María');
    await tester.enterText(campos.at(1), '2,5');
    await tester.enterText(campos.at(2), '1000');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(campos.at(2)).controller!.text,
      '1.000',
    );
    expect(find.text(r'$2.500'), findsOneWidget);

    final registrar = find.text('Registrar venta');
    await tester.ensureVisible(registrar);
    await tester.tap(registrar);
    await tester.pumpAndSettle();
    expect(guardada, isNull);
    expect(find.text('Selecciona el estado del café.'), findsOneWidget);

    final verde = find.widgetWithText(ChoiceChip, 'Verde (mojado)');
    await tester.ensureVisible(verde);
    await tester.tap(verde);
    await tester.pumpAndSettle();
    await tester.ensureVisible(registrar);
    await tester.tap(registrar);
    await tester.pumpAndSettle();

    expect(guardada?.comprador, 'María');
    expect(guardada?.totalLatas, 2.5);
    expect(guardada?.totalPagar, 2500);
    expect(guardada?.items.single.estadoCafe, EstadoCafeVenta.verde);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el historial y el detalle muestran el estado del café', (
    tester,
  ) async {
    final mixta = VentaModel.fromMap({
      'vendedor': 'María',
      'fincaId': 'norte',
      'fincaNombre': 'El Norte',
      'fecha': DateTime.now().toIso8601String(),
      'items': [
        {
          'tipoCafe': 'Café Bueno',
          'latas': 2,
          'precioPorLata': 2000,
          'estadoCafe': 'seco',
        },
        {
          'tipoCafe': 'Pasilla',
          'latas': 3,
          'precioPorLata': 1500,
          'estadoCafe': 'verde',
        },
        {'tipoCafe': 'Raspa', 'latas': 1, 'precioPorLata': 500},
      ],
    }, 'venta-mixta');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContenidoHistorialVentas(
            ventas: [mixta],
            fincas: [finca('norte', 'El Norte')],
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Seco'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Verde (mojado)'), findsOneWidget);
    await tester.tap(find.text('Seco'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle por tipo de café'), findsOneWidget);
    expect(find.text('Seco').hitTestable(), findsOneWidget);
    expect(find.text('Verde (mojado)').hitTestable(), findsOneWidget);
    expect(find.text('Estado sin registrar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
