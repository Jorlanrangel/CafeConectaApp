import 'package:cafeconecta_aplication/features/liquidacion/comprobante_liquidacion.dart';
import 'package:cafeconecta_aplication/features/liquidacion/deudas_trabajador.dart';
import 'package:cafeconecta_aplication/features/liquidacion/historial_deudas.dart';
import 'package:cafeconecta_aplication/features/liquidacion/historial_liquidaciones_screen.dart';
import 'package:cafeconecta_aplication/features/liquidacion/historial_pendiente_widget.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion_widgets.dart';
import 'package:cafeconecta_aplication/features/liquidacion/resumen_historial_liquidaciones.dart';
import 'package:cafeconecta_aplication/features/liquidacion/semanas_liquidacion.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/trabajador_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final anterior = {
    'trabajadorId': '1',
    'trabajadorNombre': 'María Peña',
    'fincaId': 'finca',
    'fincaNombre': 'El Cafetal',
    'totalKilos': 12.5,
    'precioPorKg': 850,
    'totalPagar': 10625,
    'registros': 2,
    'fecha': '2026-12-07T07:00:00',
  };

  testWidgets(
    'busca por nombre y retira al trabajador cuando ya no quedan kilos pendientes',
    (tester) async {
      final trabajadores = [
        for (final (id, nombre) in [
          ('1', 'María Peña'),
          ('2', 'Carlos Casas'),
          ('3', 'Juan Pérez'),
        ])
          TrabajadorModel(
            id: id,
            nombre: nombre,
            fincaId: 'finca',
            fincaNombre: 'El Cafetal',
            creadoEn: DateTime(2026),
          ),
      ];
      const registro = RecoleccionLiquidacion(
        id: 'a',
        lote: 'El Alto',
        fecha: null,
        kilos: 23.5,
      );
      const sinPeso = RecoleccionLiquidacion(
        id: 'b',
        lote: 'El Alto',
        fecha: null,
        kilos: null,
      );
      String? seleccionado;
      Future<void> mostrar(Map<String, List<RecoleccionLiquidacion>> datos) =>
          tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: HistorialPendienteTrabajadores(
                  trabajadores: resumirKilosPendientes(trabajadores, datos),
                  alSeleccionar: (fila) => seleccionado = fila.trabajador.id,
                ),
              ),
            ),
          );

      await mostrar({
        '1': [registro, registro],
        '2': [registro],
        '3': [sinPeso],
      });
      expect(find.text('70,5 kg'), findsOneWidget);
      expect(find.text('47 kg'), findsOneWidget);
      expect(find.text('Juan Pérez'), findsNothing);
      await tester.enterText(find.byType(TextField), 'maria pena');
      await tester.pump();
      expect(find.text('Carlos Casas'), findsNothing);
      await tester.tap(find.text('María Peña'));
      expect(seleccionado, '1');
      await mostrar({
        '2': [registro],
        '3': [sinPeso],
      });
      expect(find.text('María Peña'), findsNothing);
      await tester.tap(find.byTooltip('Borrar búsqueda'));
      await tester.pump();
      expect(find.text('Carlos Casas'), findsOneWidget);
    },
  );

  test(
    'reconstruye deudas pagadas y parciales con sus descuentos históricos',
    () {
      final adelanto = DeudaTrabajador(
        id: 'a',
        tipo: TipoDeuda.adelanto,
        concepto: '',
        fecha: DateTime.utc(2026, 12, 8),
        montoCentavos: 15000,
        saldoCentavos: 15000,
      );
      final productos = DeudaTrabajador(
        id: 'b',
        tipo: TipoDeuda.productos,
        concepto: 'Mercado',
        fecha: DateTime.utc(2026, 12, 9),
        montoCentavos: 20000,
        saldoCentavos: 20000,
      );
      Liquidacion registro(String fecha, List<DescuentoDeuda> descuentos) =>
          Liquidacion.fromMap(fecha, {
            ...anterior,
            'fecha': fecha,
            'descuentosDeuda': descuentos.map((item) => item.toMap()).toList(),
          });
      final historial = historialDeudasTrabajador(
        CuentaDeudas(3, [productos.conSaldo(14000)]),
        [
          registro('2026-12-12T12:00:00Z', [
            DescuentoDeuda(adelanto.conSaldo(5000), 5000),
            DescuentoDeuda(productos, 6000),
          ]),
          registro('2026-12-11T12:00:00Z', [DescuentoDeuda(adelanto, 10000)]),
        ],
      );
      expect(historial.map((fila) => fila.deuda.id), ['b', 'a']);
      expect(historial.first.deuda.saldoCentavos, 14000);
      expect(historial.first.pagadoCentavos, 6000);
      expect(historial.last.deuda.saldoCentavos, 0);
      expect(historial.last.abonos.map((abono) => abono.centavos), [
        5000,
        10000,
      ]);
    },
  );

  test(
    'conserva el resumen de liquidaciones anteriores sin inventar detalles',
    () {
      final liquidacion = Liquidacion.fromMap('anterior', anterior);
      expect(liquidacion.trabajador, 'María Peña');
      expect(liquidacion.total, 10625);
      expect(liquidacion.registros, 2);
      expect(liquidacion.recolecciones, isEmpty);
      expect(formatoCOP(liquidacion.total), r'$10.625');
    },
  );

  test('conserva lote, peso y fecha del desglose después de serializar', () {
    final liquidacion = Liquidacion.fromMap('nueva', {
      ...anterior,
      'recolecciones': [
        {
          'id': 'a',
          'loteNombre': 'El Alto',
          'kilos': '7,5',
          'fecha': '2026-12-05',
        },
        {'id': 'b', 'loteNombre': 'La Loma', 'kilos': 5, 'fecha': '2026-12-06'},
      ],
    });
    final leida = Liquidacion.fromMap(liquidacion.id, liquidacion.toMap());
    expect(leida.recolecciones.map((cosecha) => cosecha.id), ['b', 'a']);
    expect(leida.recolecciones.last.lote, 'El Alto');
    expect(leida.recolecciones.last.kilos, 7.5);
    expect(leida.recolecciones.last.fecha, DateTime(2026, 12, 5));
  });

  test('admite coma decimal, rechaza precios inválidos y redondea el pago', () {
    expect(leerPrecioPorKilo(' 850,50 '), 850.5);
    expect(leerPrecioPorKilo('0'), isNull);
    expect(leerPrecioPorKilo('NaN'), isNull);
    expect(leerPrecioPorKilo('-20'), isNull);
    expect(leerPrecioPorKilo('850,999'), isNull);
    expect(leerPrecioPorKilo('850.999'), 850999);
    expect(calcularPago(2.345, 850.5), 1994.42);
    expect(normalizarBusqueda('MARÍA Peña'), 'maria pena');
  });

  test(
    'separa domingos y lunes en la hora de Bogotá y conserva pesos sin fecha',
    () {
      final semanas = agruparSemanasLiquidacion([
        RecoleccionLiquidacion(
          id: 'domingo',
          lote: '',
          fecha: DateTime.utc(2026, 12, 14, 4, 59),
          kilos: 12,
        ),
        RecoleccionLiquidacion(
          id: 'lunes',
          lote: '',
          fecha: DateTime.utc(2026, 12, 14, 5),
          kilos: 8,
        ),
        const RecoleccionLiquidacion(
          id: 'sin-fecha',
          lote: '',
          fecha: null,
          kilos: 2,
        ),
      ]);
      expect(semanas.map((semana) => semana.etiqueta), [
        '7 al 13 de diciembre de 2026',
        '14 al 20 de diciembre de 2026',
        'Recolecciones sin fecha',
      ]);
      expect(semanas[0].dias.length, 7);
      expect(semanas[0].dias.last.kilos, 12);
      expect(semanas[1].dias.first.kilos, 8);
      expect(semanas.map((semana) => semana.kilos), [12, 8, 2]);
    },
  );

  test(
    'descuenta adelantos y productos en orden y conserva el saldo parcial',
    () {
      DeudaTrabajador deuda(String id, TipoDeuda tipo, int fecha, int monto) =>
          DeudaTrabajador(
            id: id,
            tipo: tipo,
            concepto: '',
            fecha: DateTime.utc(2026, 12, fecha),
            montoCentavos: monto,
            saldoCentavos: monto,
          );
      final adelanto = deuda('1', TipoDeuda.adelanto, 8, 2500000);
      final productos = deuda('2', TipoDeuda.productos, 9, 3100050);
      final cuenta = CuentaDeudas.fromMap(
        CuentaDeudas(2, [productos, adelanto]).toMap(),
      );
      final primerPago = cuenta.calcular(4000000);
      expect(primerPago.neto, 0);
      expect(primerPago.descuentos.map((descuento) => descuento.centavos), [
        2500000,
        1500000,
      ]);
      expect(primerPago.cuenta.pendientes.single.id, productos.id);
      expect(primerPago.cuenta.saldo, 1600050);
      final segundoPago = primerPago.cuenta.calcular(2000000);
      expect(segundoPago.neto, 399950);
      expect(segundoPago.cuenta.saldo, 0);
      expect(segundoPago.cuenta.pendientes, isEmpty);
    },
  );

  test(
    'el archivo y el PDF conservan los descuentos y varias semanas',
    () async {
      final adelanto = DeudaTrabajador(
        id: 'd',
        tipo: TipoDeuda.adelanto,
        concepto: 'Adelanto de María',
        fecha: DateTime.utc(2026, 12, 7),
        montoCentavos: 200000,
        saldoCentavos: 200000,
      );
      final cosechas = List.generate(
        30,
        (indice) => RecoleccionLiquidacion(
          id: 'c$indice',
          lote: 'El Alto',
          fecha: DateTime.utc(2026, 12, 7 + 7 * indice, 12),
          kilos: 1,
        ),
      );
      final registro = Liquidacion.fromMap('nueva', {
        ...anterior,
        'totalKilos': 30,
        'totalBruto': 25500,
        'totalDescontado': 2000,
        'totalPagar': 23500,
        'saldoDeuda': 0,
        'registros': cosechas.length,
        'descuentosDeuda': [DescuentoDeuda(adelanto, 200000).toMap()],
        'recolecciones': cosechas.map((cosecha) => cosecha.toMap()).toList(),
      });
      final leida = Liquidacion.fromMap(registro.id, registro.toMap());
      expect(leida.totalBruto, 25500);
      expect(leida.total, 23500);
      expect(leida.descuentos.single.deuda.concepto, 'Adelanto de María');
      final bytes = await generarComprobanteLiquidacion(leida);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(3000));
    },
  );

  test('separa el mes actual de las liquidaciones de los últimos 12 meses', () {
    final datos = [
      ('2025-12-02T23:59:59', 800),
      ('2025-12-03T00:00:00', 300),
      ('2026-11-30T23:59:59', 200),
      ('2026-12-01T00:00:00', 500),
      ('2026-12-03T12:01:00', 900),
      (null, 200),
      ('2026-12-02T10:00:00', null),
    ];
    final registros = [
      for (final (fecha, monto) in datos)
        Liquidacion.fromMap('registro', {
          ...anterior,
          'fecha': fecha,
          'totalPagar': monto,
        }),
    ];
    final resumen = ResumenHistorial.calcular(
      registros,
      ahora: DateTime(2026, 12, 3, 12),
    );

    expect(resumen.mes, 500);
    expect(resumen.montosPorDia.first, 500);
    expect(resumen.montosPorDia.length, 31);
    expect(resumen.cantidadAnual, 4);
    expect(resumen.incompleto, isTrue);
  });

  testWidgets('la gráfica muestra el mes y el contador de doce meses', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ResumenHistorialLiquidaciones(
            resumen: ResumenHistorial(
              montosPorDia: [300, 700],
              cantidadAnual: 4,
              incompleto: false,
            ),
          ),
        ),
      ),
    );
    expect(find.text(r'$1.000'), findsOneWidget);
    expect(find.byTooltip(r'Día 2 · $700'), findsOneWidget);
    expect(find.text('Liquidaciones en los últimos 12 meses'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Últimos 7 días'), findsNothing);
  });

  testWidgets(
    'las fincas eliminadas quedan en el historial pero salen del filtro',
    (tester) async {
      final fecha = DateTime.now();
      FincaModel finca(String id, String nombre) => FincaModel(
        id: id,
        nombre: nombre,
        departamento: '',
        municipio: '',
        vereda: '',
        altura: 0,
        hectareas: 0,
        creadaEn: fecha,
      );
      final historial = [
        Liquidacion.fromMap('eliminada', {
          ...anterior,
          'fincaId': 'corazon',
          'fincaNombre': 'Corazón',
          'fecha': fecha.toIso8601String(),
        }),
        Liquidacion.fromMap('activa', {
          ...anterior,
          'fincaId': 'esperanza',
          'fincaNombre': 'La Esperanza',
          'fecha': fecha.toIso8601String(),
        }),
      ];
      Future<void> mostrar(List<FincaModel> fincas) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContenidoHistorialLiquidaciones(
              historial: historial,
              fincas: fincas,
              mensajeVacio: 'Sin liquidaciones',
            ),
          ),
        ),
      );
      DropdownButton<String> filtro() =>
          tester.widget(find.byType(DropdownButton<String>));
      int cantidad() =>
          tester
              .widget<ResumenHistorialLiquidaciones>(
                find.byType(ResumenHistorialLiquidaciones),
              )
              .resumen
              .cantidadAnual;

      final esperanza = finca('esperanza', 'La Esperanza');
      final nueva = finca('nueva', 'Finca nueva');
      await mostrar([esperanza, nueva]);
      expect(filtro().items!.map((opcion) => opcion.value), [
        null,
        'esperanza',
        'nueva',
      ]);
      expect(cantidad(), 2);

      filtro().onChanged!('esperanza');
      await tester.pump();
      expect(filtro().value, 'esperanza');
      expect(cantidad(), 1);

      await mostrar([nueva]);
      expect(filtro().value, isNull);
      expect(filtro().items!.map((opcion) => opcion.value), [null, 'nueva']);
      expect(cantidad(), 2);
    },
  );

  testWidgets(
    'el detalle muestra el resumen anterior y avisa si falta el desglose',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DetalleLiquidacionScreen(
            registro: Liquidacion.fromMap('anterior', anterior),
          ),
        ),
      );
      expect(find.text('María Peña'), findsOneWidget);
      expect(find.text(r'$10.625'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('no está disponible'),
        200,
      );
      expect(find.textContaining('no está disponible'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
