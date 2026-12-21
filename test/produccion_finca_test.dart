import 'package:cafeconecta_aplication/features/dashboard/estadisticas_screen.dart';
import 'package:cafeconecta_aplication/features/dashboard/produccion_finca.dart';
import 'package:cafeconecta_aplication/features/gastos/gasto_finca.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion.dart';
import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/ventas/ventas_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final hoy = DateTime.utc(2026, 12, 17);
  final datos = DatosProduccionFinca(
    pendientes: [
      CosechaModel.fromMap({
        'trabajadorId': 'a',
        'trabajadorNombre': 'Ana',
        'loteNombre': 'El Alto',
        'kilos': 25,
        'fecha': '2026-12-17T03:00:00Z',
      }, 'c1'),
      CosechaModel.fromMap({
        'trabajadorId': 'a',
        'trabajadorNombre': 'Ana',
        'loteNombre': 'El Alto',
        'kilos': 10,
        'fecha': '2026-12-17T15:00:00Z',
      }, 'c2'),
    ],
    liquidaciones: [
      Liquidacion.fromMap('p1', {
        'trabajadorId': 'a',
        'trabajadorNombre': 'Ana',
        'fecha': '2026-12-17T15:00:00Z',
        'totalKilos': 25,
        'totalPagar': 45000,
        'recolecciones': [
          {
            'id': 'c1',
            'kilos': 25,
            'loteNombre': 'El Alto',
            'fecha': '2026-12-17T03:00:00Z',
          },
        ],
      }),
      Liquidacion.fromMap('p2', {
        'trabajadorId': 'b',
        'trabajadorNombre': 'Luis',
        'fecha': '2026-11-01T15:00:00Z',
        'totalKilos': 8,
        'totalPagar': 20000,
      }),
    ],
    ventas: [
      VentaModel.fromMap({
        'fecha': '2026-12-17T15:00:00Z',
        'totalPagar': 100000,
        'totalLatas': 17,
      }, 'v1'),
    ],
    gastos: [
      GastoFinca(
        fecha: hoy,
        categoria: CategoriaGasto.abono,
        concepto: 'Abono',
        centavos: 1000000,
      ),
    ],
    gastosInvalidos: 0,
  );

  test(
    'reconcilia la producción por cosecha y los pagos por fecha de movimiento',
    () {
      final mes = ResumenProduccionFinca(datos, PeriodoFinca.dias, hoy);
      expect(mes.kilos, 35);
      expect(mes.serie[mes.serie.length - 2].kilos, 25);
      expect(mes.serie.last.kilos, 10);
      expect(mes.porTrabajador.first, (nombre: 'Ana', kilos: 35.0));
      expect(mes.costos, 5500000);
      expect(mes.resultado, 4500000);
      expect(mes.margen, 45);
      final todo = ResumenProduccionFinca(datos, PeriodoFinca.historico, hoy);
      expect(todo.kilos, 43);
      expect(todo.kilosSinFecha, 8);
      expect(todo.serie.fold(0.0, (suma, punto) => suma + punto.kilos), 35);
      expect(todo.costos, 7500000);
    },
  );

  testWidgets(
    'las gráficas cambian de serie y permiten consultar un punto del periodo',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                PanelProduccionFinca(
                  resumen: ResumenProduccionFinca(
                    datos,
                    PeriodoFinca.dias,
                    hoy,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final resultado = find.text('Resultado acumulado');
      await tester.ensureVisible(resultado);
      await tester.tap(resultado);
      await tester.pumpAndSettle();
      expect(find.textContaining('Resultado  '), findsOneWidget);
      final anterior = find.byTooltip('Punto anterior');
      await tester.ensureVisible(anterior);
      await tester.tap(anterior);
      await tester.pumpAndSettle();
      expect(find.textContaining(r'Resultado  $0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
