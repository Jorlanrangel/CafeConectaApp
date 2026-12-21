import 'package:cafeconecta_aplication/features/Calendario de actividades/cuadricula_tareas.dart';
import 'package:cafeconecta_aplication/features/Calendario de actividades/selector_periodo_tarea.dart';
import 'package:cafeconecta_aplication/features/Calendario de actividades/tarea.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tarea = Tarea(
    fincaId: 'finca',
    finca: 'La Esperanza',
    loteId: 'lote',
    lote: 'Lote norte',
    responsables: const {'trabajador': 'Ana', 'otro': 'Luis'},
    inicio: DateTime.utc(2026, 11, 29),
    fin: DateTime.utc(2026, 12, 1),
    titulo: 'Poda',
    descripcion: '',
    tipo: 'Poda',
  );

  test('el periodo incluye ambos extremos y vence al día siguiente', () {
    expect(tarea.incluye(DateTime.utc(2026, 11, 28)), isFalse);
    expect(tarea.incluye(tarea.inicio), isTrue);
    expect(tarea.incluye(tarea.fin), isTrue);
    expect(tarea.estadoEn(tarea.fin), EstadoTarea.pendiente);
    expect(tarea.estadoEn(DateTime.utc(2026, 12, 2)), EstadoTarea.vencida);
  });

  test('Firestore conserva responsables, fechas y estado al volver a leer', () {
    final guardada = Tarea.fromMap('tarea', {
      ...tarea.toMap(),
      'completada': true,
    });
    expect(guardada.responsables, tarea.responsables);
    expect(guardada.inicio, tarea.inicio);
    expect(guardada.fin, tarea.fin);
    expect(
      guardada.estadoEn(DateTime.utc(2026, 12, 2)),
      EstadoTarea.completada,
    );
  });

  test('el aviso cruza de mes a las ocho de la mañana en Bogotá', () {
    expect(tarea.fechaRecordatorio.toUtc(), DateTime.utc(2026, 11, 30, 13));
  });

  testWidgets('confirma inicio y fin en el mismo calendario', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final form = GlobalKey<FormState>();
    DateTimeRange? periodo;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Form(
            key: form,
            child: SingleChildScrollView(
              child: SelectorPeriodoTarea(
                fechaInicial: tarea.inicio,
                onChanged: (value) => periodo = value,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Seleccionar fechas'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(tarea.inicio)));
    await tester.pumpAndSettle();
    final aceptar = find.widgetWithText(FilledButton, 'Aceptar');
    await tester.tap(aceptar);
    await tester.pumpAndSettle();
    expect(find.text('Selecciona la fecha de finalización'), findsOneWidget);
    expect(find.byType(CuadriculaTareas), findsOneWidget);
    expect(find.byType(DateRangePickerDialog), findsNothing);
    expect(form.currentState!.validate(), isFalse);

    final anteriorAlInicio = find.byKey(
      ValueKey(tarea.inicio.subtract(const Duration(days: 1))),
    );
    await tester.tap(anteriorAlInicio);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(aceptar).onPressed, isNull);

    final mesSiguiente = find.byIcon(Icons.chevron_right);
    await tester.tap(mesSiguiente);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(720, 360);
    await tester.pumpAndSettle();
    final fin = find.byKey(ValueKey(tarea.fin));
    await tester.ensureVisible(fin);
    await tester.tap(fin);
    await tester.pumpAndSettle();
    await tester.ensureVisible(aceptar);
    await tester.tap(aceptar);
    await tester.pumpAndSettle();
    expect(periodo, DateTimeRange(start: tarea.inicio, end: tarea.fin));
    expect(form.currentState!.validate(), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la casilla conserva los colores de estados simultáneos', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CasillaDiaTareas(
          dia: tarea.inicio,
          seleccionado: true,
          hoy: false,
          estados: const {EstadoTarea.pendiente, EstadoTarea.vencida},
        ),
      ),
    );
    final casilla = tester.widget<Container>(
      find.byKey(ValueKey(tarea.inicio)),
    );
    final fondo = casilla.decoration! as BoxDecoration;
    expect((fondo.gradient! as LinearGradient).colors.toSet(), {
      EstadoTarea.pendiente.fondo,
      EstadoTarea.vencida.fondo,
    });
    expect(fondo.border, Border.all(color: verdeCalendario, width: 2));
  });
}
