import 'dart:convert';

import 'package:http/http.dart' as http;

class DiaPronostico {
  const DiaPronostico({
    required this.fecha,
    required this.minima,
    required this.maxima,
    required this.probabilidadLluvia,
    required this.codigo,
  });

  final DateTime fecha;
  final double? minima;
  final double? maxima;
  final int? probabilidadLluvia;
  final int? codigo;
}

class PronosticoService {
  PronosticoService({http.Client? cliente})
    : _cliente = cliente ?? http.Client();

  final http.Client _cliente;
  static const _variables =
      'weather_code,temperature_2m_min,temperature_2m_max,precipitation_probability_max';
  Uri? _ultimaConsulta;
  DateTime? _actualizado;
  List<DiaPronostico>? _guardado;

  Future<List<DiaPronostico>> consultar(double latitud, double longitud) async {
    final consulta = Uri.https('api.open-meteo.com', '/v1/forecast', {
      // La resolución del pronóstico permite enviar coordenadas aproximadas.
      'latitude': latitud.toStringAsFixed(2),
      'longitude': longitud.toStringAsFixed(2),
      'daily': _variables,
      'temperature_unit': 'celsius',
      'timezone': 'auto',
      'forecast_days': '7',
    });
    final actualizado = _actualizado;
    final ahora = DateTime.now();
    if (consulta == _ultimaConsulta &&
        actualizado != null &&
        ahora.day == actualizado.day &&
        ahora.difference(actualizado) < const Duration(minutes: 30) &&
        _guardado != null) {
      return _guardado!;
    }

    final respuesta = await _cliente
        .get(consulta)
        .timeout(const Duration(seconds: 12));
    if (respuesta.statusCode != 200) throw const PronosticoNoDisponible();
    final dias = leerPronostico(jsonDecode(respuesta.body));
    _ultimaConsulta = consulta;
    _actualizado = ahora;
    _guardado = dias;
    return dias;
  }

  void dispose() => _cliente.close();
}

List<DiaPronostico> leerPronostico(Object? respuesta) {
  final datos = respuesta is Map ? respuesta['daily'] : null;
  final fechas = datos is Map ? datos['time'] : null;
  if (datos is! Map || fechas is! List || fechas.length < 7) {
    throw const FormatException('Pronóstico incompleto');
  }

  double? valor(String campo, int indice) {
    final serie = datos[campo];
    if (serie is! List || indice >= serie.length) return null;
    final valor = serie[indice];
    return valor is num && valor.isFinite ? valor.toDouble() : null;
  }

  final dias = <DiaPronostico>[];
  for (var i = 0; i < 7; i++) {
    final texto = fechas[i];
    final fecha = texto is String ? DateTime.tryParse(texto) : null;
    if (fecha == null) {
      throw const FormatException('Fecha de pronóstico inválida');
    }
    final lluvia = valor('precipitation_probability_max', i);
    dias.add(
      DiaPronostico(
        fecha: fecha,
        minima: valor('temperature_2m_min', i),
        maxima: valor('temperature_2m_max', i),
        probabilidadLluvia:
            lluvia != null && lluvia >= 0 && lluvia <= 100
                ? lluvia.round()
                : null,
        codigo: valor('weather_code', i)?.toInt(),
      ),
    );
  }
  if (dias.every(
    (dia) =>
        dia.codigo == null &&
        dia.minima == null &&
        dia.maxima == null &&
        dia.probabilidadLluvia == null,
  )) {
    throw const FormatException('Pronóstico sin datos meteorológicos');
  }
  return List.unmodifiable(dias);
}

class PronosticoNoDisponible implements Exception {
  const PronosticoNoDisponible();
}
