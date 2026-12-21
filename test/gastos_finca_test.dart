import 'package:cafeconecta_aplication/features/gastos/gasto_finca.dart';
import 'package:cafeconecta_aplication/features/gastos/informe_gastos.dart';
import 'package:cafeconecta_aplication/features/gastos/panel_gastos.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

GastoFinca _manual(DateTime fecha, CategoriaGasto categoria, int centavos) =>
    GastoFinca(
      fecha: fecha,
      categoria: categoria,
      concepto: categoria.etiqueta,
      centavos: centavos,
    );

Liquidacion _liquidacion(String fecha, {double neto = 70000}) =>
    Liquidacion.fromMap('l-1', {
      'trabajadorNombre': 'María Peña',
      'fincaId': 'el-cafetal',
      'fecha': fecha,
      'totalBruto': 100000,
      'totalDescontado': 30000,
      'totalPagar': neto,
    });

void main() {
  test(
    'suma por periodo y categoría e incluye el pago neto en la fecha de Bogotá',
    () {
      final gasto =
          GastoFinca.desdeLiquidacion(_liquidacion('2027-01-01T03:00:00Z'))!;
      expect(gasto.fecha, DateTime.utc(2026, 12, 31));
      expect(gasto.centavos, 7000000);
      expect(gasto.categoria, CategoriaGasto.pagosObreros);
      expect(
        GastoFinca.desdeLiquidacion(
          _liquidacion('2027-01-01T03:00:00Z', neto: 0),
        ),
        isNull,
      );
      final resumen = ResumenGastosFinca(
        [
          gasto,
          _manual(
            DateTime.utc(2026, 3, 1),
            CategoriaGasto.fertilizante,
            850000,
          ),
          _manual(
            DateTime.utc(2026, 12, 20),
            CategoriaGasto.pagosObreros,
            500000,
          ),
          _manual(DateTime.utc(2027, 1, 1), CategoriaGasto.comida, 100000),
        ],
        anio: 2026,
        mes: 12,
      );
      expect(resumen.totalMes, 7500000);
      expect(resumen.totalAnio, 8350000);
      expect(resumen.porMes[2], 850000);
      expect(resumen.porCategoriaMes[CategoriaGasto.fertilizante], 0);
      expect(resumen.porCategoriaAnio[CategoriaGasto.pagosObreros], 7500000);
    },
  );

  test('conserva centavos y una fecha de gasto manual al volver a leer', () {
    expect(leerCentavosGasto('25000,50'), 2500050);
    expect(leerCentavosGasto('200.000,50'), 20000050);
    expect(leerCentavosGasto('75.4'), 7540);
    expect(leerCentavosGasto('0'), isNull);
    expect(leerCentavosGasto('1,234'), isNull);
    final gasto = _manual(
      DateTime.utc(2026, 12, 1),
      CategoriaGasto.envio,
      2500050,
    );
    final leido = GastoFinca.desdeDatos(gasto.toMap())!;
    expect(leido.fecha, gasto.fecha);
    expect(leido.centavos, 2500050);
    expect(leido.categoria, CategoriaGasto.envio);
  });

  testWidgets('las categorías filtran y la gráfica cabe en un teléfono', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final resumen = ResumenGastosFinca(
      [_manual(DateTime.utc(2026, 12, 1), CategoriaGasto.envio, 2500050)],
      anio: 2026,
      mes: 12,
    );
    CategoriaGasto? seleccion;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              GraficaMensualGastos(resumen: resumen, alSeleccionar: (_) {}),
              CategoriasGastos(
                totales: resumen.porCategoriaMes,
                seleccionada: null,
                alSeleccionar: (categoria) => seleccion = categoria,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Gastos de envío'));
    await tester.tap(find.text('Gastos de envío'));
    expect(seleccion, CategoriaGasto.envio);
    expect(tester.takeException(), isNull);
  });

  test(
    'genera un informe PDF que admite un historial anual de varias páginas',
    () async {
      final gastos = List.generate(
        60,
        (i) => _manual(
          DateTime.utc(2026, 1, i + 1),
          CategoriaGasto.comida,
          2500050,
        ),
      );
      final informe = await generarInformeGastos(
        'El Cafetal',
        ResumenGastosFinca(gastos, anio: 2026, mes: 2),
        detalleAnual: true,
      );
      expect(String.fromCharCodes(informe.take(5)), '%PDF-');
      expect(informe.length, greaterThan(3000));
    },
  );
}
