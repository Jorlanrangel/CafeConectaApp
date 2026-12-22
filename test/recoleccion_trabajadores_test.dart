import 'dart:async';

import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/recoleccion_screen.dart';
import 'package:cafeconecta_aplication/features/recoleccion/recoleccion_service.dart';
import 'package:cafeconecta_aplication/features/recoleccion/trabajador_model.dart';
import 'package:cafeconecta_aplication/features/recoleccion/trabajadores_dialogos.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:cafeconecta_aplication/fincas/lote_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('guía al primer campo inválido al guardar la cosecha', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 410));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final datos = _DatosPrueba();
    await tester.pumpWidget(MaterialApp(home: RecoleccionScreen(datos: datos)));
    await tester.pumpAndSettle();

    Future<void> guardar() async {
      final boton = find.text('Guardar cosecha');
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      await tester.tap(boton);
      await tester.pumpAndSettle();
    }

    final finca = find.widgetWithText(DropdownButtonFormField<String>, 'Finca');
    final lote = find.widgetWithText(DropdownButtonFormField<String>, 'Lote');
    final kilos = find.widgetWithText(TextFormField, 'Kilos recolectados');
    await guardar();
    expect(
      find.text('Selecciona una finca para registrar la cosecha.'),
      findsOneWidget,
    );
    expect(finca.hitTestable(), findsOneWidget);

    await tester.tap(finca);
    await tester.pumpAndSettle();
    await tester.tap(find.text('El Cafetal').last);
    await tester.pump();
    datos.trabajadores.add([datos.anterior]);
    await tester.pumpAndSettle();

    await guardar();
    expect(
      find.text('Selecciona un lote de esta finca.').hitTestable(),
      findsOneWidget,
    );
    expect(lote.hitTestable(), findsOneWidget);
    expect(find.text('Ingresa los kilos recolectados.'), findsNothing);
    expect(datos.cosechas, isEmpty);

    await tester.tap(lote);
    await tester.pumpAndSettle();
    await tester.tap(find.text('La Loma').last);
    await tester.pumpAndSettle();
    expect(find.text('Selecciona un lote de esta finca.'), findsNothing);

    await guardar();
    expect(
      find
          .text('Selecciona un trabajador para registrar la cosecha.')
          .hitTestable(),
      findsOneWidget,
    );
    final trabajador = find.widgetWithText(ListTile, 'Ana Ruiz');
    await tester.ensureVisible(trabajador);
    await tester.pumpAndSettle();
    await tester.tap(trabajador);
    await tester.pumpAndSettle();

    await guardar();
    expect(
      find.text('Ingresa los kilos recolectados.').hitTestable(),
      findsOneWidget,
    );
    await tester.enterText(kilos, '0');
    await tester.pumpAndSettle();
    expect(find.text('El peso debe ser mayor a 0 kg.'), findsOneWidget);
    await tester.enterText(kilos, '3,5');
    await tester.pumpAndSettle();
    expect(find.text('El peso debe ser mayor a 0 kg.'), findsNothing);
    await guardar();
    expect(datos.cosechas.single.loteId, 'lote');
    expect(datos.cosechas.single.kilos, 3.5);

    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(datos.trabajadores.close());
  });

  Future<void> abrirFinca(WidgetTester tester, _DatosPrueba datos) async {
    await tester.pumpWidget(MaterialApp(home: RecoleccionScreen(datos: datos)));
    await tester.pumpAndSettle();
    tester
        .widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>).first,
        )
        .onChanged!('finca');
    await tester.pump();
    datos.trabajadores.add([datos.anterior]);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'el trabajador agregado aparece seleccionado sin volver a elegir finca',
    (tester) async {
      final datos = _DatosPrueba();
      await abrirFinca(tester, datos);

      final buscar = find.widgetWithText(TextField, 'Buscar trabajador');
      await tester.enterText(buscar, 'Ana');
      await tester.pump();
      await tester.tap(find.text('Agregar trabajador'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre completo'),
        'Luis Mora',
      );
      await tester.tap(find.text('Guardar trabajador'));
      await tester.pumpAndSettle();

      final luis = find.widgetWithText(ListTile, 'Luis Mora');
      expect(tester.widget<ListTile>(luis).selected, isTrue);
      expect(
        tester.widget<ListTile>(find.byType(ListTile).first).title,
        isA<Text>().having((texto) => texto.data, 'nombre', 'Luis Mora'),
      );
      expect(datos.consultasFinca, ['finca']);
      datos.trabajadores.add([datos.anterior]);
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(luis).selected, isTrue);

      datos.trabajadores.add([datos.anterior, datos.nuevo!]);
      await tester.pumpAndSettle();
      expect(luis, findsOneWidget);
      expect(tester.widget<ListTile>(luis).selected, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(datos.trabajadores.close());
    },
  );

  testWidgets(
    'muestra los kilos antes de eliminar y cancelar conserva al trabajador',
    (tester) async {
      final datos = _DatosPrueba();
      await abrirFinca(tester, datos);
      Future<void> abrirAdvertencia() async {
        final menu = find.byTooltip('Opciones de Ana Ruiz');
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Eliminar trabajador'));
        await tester.pumpAndSettle();
      }

      await abrirAdvertencia();
      expect(find.text('5,5 kg pendientes de liquidar'), findsOneWidget);
      expect(find.text('2 registros de recolección'), findsOneWidget);
      expect(datos.eliminados, isEmpty);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(datos.eliminados, isEmpty);
      expect(find.widgetWithText(ListTile, 'Ana Ruiz'), findsOneWidget);

      await abrirAdvertencia();
      await tester.tap(find.text('Eliminar de todos modos'));
      await tester.pumpAndSettle();
      expect(datos.eliminados.single.trabajadorId, 'ana');
      expect(datos.eliminados.single.kilos, 5.5);
      expect(find.widgetWithText(ListTile, 'Ana Ruiz'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(datos.trabajadores.close());
    },
  );

  testWidgets('no permite el borrado si falla la consulta del saldo', (
    tester,
  ) async {
    final datos = _DatosPrueba()..fallarConsulta = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EliminarTrabajadorDialogo(
            trabajador: datos.anterior,
            datos: datos,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final eliminar = find.widgetWithText(FilledButton, 'Eliminar trabajador');
    expect(tester.widget<FilledButton>(eliminar).onPressed, isNull);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(datos.eliminados, isEmpty);
    unawaited(datos.trabajadores.close());
  });
}

class _DatosPrueba extends RecoleccionService {
  final trabajadores = StreamController<List<TrabajadorModel>>.broadcast();
  final consultasFinca = <String>[];
  final eliminados = <PendientesTrabajador>[];
  final cosechas = <CosechaModel>[];
  final anterior = TrabajadorModel(
    id: 'ana',
    nombre: 'Ana Ruiz',
    fincaId: 'finca',
    fincaNombre: 'El Cafetal',
    creadoEn: DateTime(2026),
  );
  TrabajadorModel? nuevo;
  bool fallarConsulta = false;

  @override
  Future<void> guardarCosecha(CosechaModel cosecha) async {
    cosechas.add(cosecha);
  }

  @override
  Stream<List<FincaModel>> obtenerFincas() => Stream.value([
    FincaModel(
      id: 'finca',
      nombre: 'El Cafetal',
      departamento: '',
      municipio: '',
      vereda: '',
      altura: 0,
      hectareas: 0,
      creadaEn: DateTime(2026),
    ),
  ]);

  @override
  Stream<List<LoteModel>> obtenerLotes(String fincaId) => Stream.value([
    LoteModel(
      id: 'lote',
      nombre: 'La Loma',
      altura: 0,
      variedad: '',
      fincaId: fincaId,
      creadoEn: DateTime(2026),
    ),
  ]);

  @override
  Stream<List<TrabajadorModel>> obtenerTrabajadoresPorFinca(String fincaId) {
    consultasFinca.add(fincaId);
    return trabajadores.stream;
  }

  @override
  Future<TrabajadorModel> guardarTrabajador(TrabajadorModel trabajador) async {
    nuevo = TrabajadorModel.fromMap(trabajador.toMap(), 'luis');
    return nuevo!;
  }

  @override
  Future<PendientesTrabajador> consultarPendientes(String trabajadorId) async {
    if (fallarConsulta) throw StateError('Sin conexión');
    return PendientesTrabajador(
      trabajadorId: trabajadorId,
      revision: 1,
      pesos: {'uno': 2.5, 'dos': 3},
    );
  }

  @override
  Future<void> eliminarTrabajador(PendientesTrabajador revisado) async {
    eliminados.add(revisado);
  }
}
