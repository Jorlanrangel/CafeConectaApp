import 'package:timezone/timezone.dart' as tz;

import '../Calendario de actividades/tarea.dart';
import '../recoleccion/resumen_recoleccion.dart' show lunesRecoleccion;
import 'liquidacion.dart';

class DiaLiquidacion {
  const DiaLiquidacion(this.fecha, this.registros);

  final DateTime? fecha;
  final List<RecoleccionLiquidacion> registros;
  double get kilos =>
      registros.fold(0.0, (suma, registro) => suma + registro.kilos!);

  String get etiqueta {
    final dia = fecha;
    if (dia == null) return 'Sin fecha';
    const nombres = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    return '${nombres[dia.weekday - 1]} ${dia.day}';
  }
}

class SemanaLiquidacion {
  const SemanaLiquidacion(this.lunes, this.dias);

  final DateTime? lunes;
  final List<DiaLiquidacion> dias;
  double get kilos => dias.fold(0.0, (suma, dia) => suma + dia.kilos);
  String get etiquetaTotal =>
      lunes == null ? 'Total sin fecha' : 'Total de la semana';

  String get etiqueta {
    final inicio = lunes;
    if (inicio == null) return 'Recolecciones sin fecha';
    final domingo = inicio.add(const Duration(days: 6));
    return inicio.year == domingo.year && inicio.month == domingo.month
        ? '${inicio.day} al ${fechaCompletaLiquidacion(domingo)}'
        : '${fechaCompletaLiquidacion(inicio)} al ${fechaCompletaLiquidacion(domingo)}';
  }
}

String fechaCompletaLiquidacion(DateTime fecha) {
  const meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  return '${fecha.day} de ${meses[fecha.month - 1]} de ${fecha.year}';
}

List<SemanaLiquidacion> agruparSemanasLiquidacion(
  Iterable<RecoleccionLiquidacion> recolecciones,
) {
  final dias = <DateTime, List<RecoleccionLiquidacion>>{};
  final lunes = <DateTime>{};
  final sinFecha = <RecoleccionLiquidacion>[];
  for (final registro in recolecciones.where(
    (registro) => registro.liquidable,
  )) {
    final fecha = registro.fecha;
    if (fecha == null) {
      sinFecha.add(registro);
      continue;
    }
    final dia = diaCivil(tz.TZDateTime.from(fecha, zonaBogota));
    lunes.add(lunesRecoleccion(dia));
    (dias[dia] ??= []).add(registro);
  }
  return [
    for (final inicio in lunes.toList()..sort())
      SemanaLiquidacion(inicio, [
        for (var i = 0; i < 7; i++)
          DiaLiquidacion(
            inicio.add(Duration(days: i)),
            dias[inicio.add(Duration(days: i))] ?? [],
          ),
      ]),
    if (sinFecha.isNotEmpty)
      SemanaLiquidacion(null, [DiaLiquidacion(null, sinFecha)]),
  ];
}
