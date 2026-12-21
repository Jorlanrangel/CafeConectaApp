import 'dart:async';
import 'dart:convert';

import 'package:cafeconecta_aplication/features/Calendario de actividades/tarea.dart';
import 'package:cafeconecta_aplication/features/home/aviso_tareas_home.dart';
import 'package:cafeconecta_aplication/features/home/pronostico_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  Tarea tarea(String titulo, DateTime fin, {bool completada = false}) => Tarea(
    fincaId: 'finca',
    finca: 'El Cafetal',
    loteId: 'lote',
    lote: 'La Loma',
    responsables: const {'yo-mismo': 'Yo'},
    inicio: fin.subtract(const Duration(days: 2)),
    fin: fin,
    titulo: titulo,
    descripcion: '',
    tipo: '',
    completada: completada,
  );

  test('prioriza tareas pendientes que vencen hoy y mañana', () {
    final hoy = DateTime.utc(2026, 12, 31);
    final lista = [
      tarea('Más adelante', DateTime.utc(2027, 1, 2)),
      tarea('Mañana', DateTime.utc(2027)),
      tarea('Hoy completada', hoy, completada: true),
      tarea('Ayer vencida', DateTime.utc(2026, 12, 30)),
      tarea('Hoy pendiente', hoy),
    ];
    expect(tareasPorVencer(lista, hoy).map((tarea) => tarea.titulo), [
      'Hoy pendiente',
      'Mañana',
    ]);
  });

  testWidgets('el aviso deja de palpitar al completar la tarea', (
    tester,
  ) async {
    final stream = StreamController<List<Tarea>>();
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AvisoTareasHome(tareas: stream.stream))),
    );
    final hoy = hoyBogota();
    stream.add([tarea('Revisar el lote', hoy)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Vence hoy · El Cafetal'), findsOneWidget);
    final pulso = find.byWidgetPredicate(
      (widget) => widget is Transform && widget.transform.storage[0] > 1,
    );
    expect(pulso, findsOneWidget);

    stream.add([tarea('Revisar el lote', hoy, completada: true)]);
    await tester.pump();
    expect(pulso, findsNothing);
    expect(find.text('Sin tareas próximas a vencer'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(stream.close());
    await tester.pump();
  });

  final respuesta = {
    'daily': {
      'time': [for (var dia = 1; dia <= 7; dia++) '2026-12-0$dia'],
      'temperature_2m_min': [13, 14, null, 15, 16, 16, 14],
      'temperature_2m_max': [22, 24, 25, 24, 24, 25, 23],
      'precipitation_probability_max': [0, 40, 90, 50, null, 10, 30],
      'weather_code': [0, 3, 61, 53, 2, 1, 3],
    },
  };

  test(
    'consulta siete días con coordenadas aproximadas y reutiliza el resultado',
    () async {
      var llamadas = 0;
      final servicio = PronosticoService(
        cliente: MockClient((solicitud) async {
          llamadas++;
          expect(solicitud.url.host, 'api.open-meteo.com');
          expect(solicitud.url.path, '/v1/forecast');
          expect(solicitud.url.queryParameters['latitude'], '4.71');
          expect(solicitud.url.queryParameters['longitude'], '-74.07');
          expect(solicitud.url.queryParameters['forecast_days'], '7');
          expect(solicitud.url.queryParameters['timezone'], 'auto');
          return http.Response(jsonEncode(respuesta), 200);
        }),
      );
      addTearDown(servicio.dispose);
      final pronostico = await servicio.consultar(4.71234, -74.07034);
      expect(pronostico, hasLength(7));
      expect(pronostico.first.fecha, DateTime(2026, 12));
      expect(pronostico.first.probabilidadLluvia, 0);
      expect(pronostico[2].minima, isNull);
      expect(pronostico[2].codigo, 61);
      expect(await servicio.consultar(4.713, -74.069), same(pronostico));
      expect(llamadas, 1);
    },
  );

  test('distingue respuestas incompletas y errores del servicio', () async {
    expect(() => leerPronostico({'daily': {}}), throwsFormatException);
    final servicio = PronosticoService(
      cliente: MockClient((_) async => http.Response('', 429)),
    );
    addTearDown(servicio.dispose);
    await expectLater(
      servicio.consultar(4.71, -74.07),
      throwsA(isA<PronosticoNoDisponible>()),
    );
  });
}
