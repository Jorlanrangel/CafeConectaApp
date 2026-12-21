import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import 'tarea.dart';

final primerDiaTareas = DateTime.utc(2000);
final ultimoDiaTareas = DateTime.utc(2100, 12, 31);
const verdeCalendario = Color(0xFF28613E);
const bordeCalendario = Color(0xFFDCE5DA);
const fondoCalendario = Color(0xFFF3F6EF);
const diasSemanaTareas = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];

extension ColoresEstadoTarea on EstadoTarea {
  Color get fondo => switch (this) {
    EstadoTarea.pendiente => const Color(0xFFFFE9BF),
    EstadoTarea.completada => const Color(0xFFD7EEDB),
    EstadoTarea.vencida => const Color(0xFFF9DADF),
  };

  Color get acento => switch (this) {
    EstadoTarea.pendiente => const Color(0xFF845000),
    EstadoTarea.completada => verdeCalendario,
    EstadoTarea.vencida => const Color(0xFF952634),
  };
}

class CuadriculaTareas extends StatelessWidget {
  const CuadriculaTareas({
    super.key,
    required this.enfoque,
    required this.hoy,
    required this.onDaySelected,
    required this.onPageChanged,
    this.seleccionado,
    this.inicio,
    this.estadosEn,
  });

  final DateTime enfoque;
  final DateTime hoy;
  final DateTime? seleccionado;
  final DateTime? inicio;
  final Set<EstadoTarea> Function(DateTime)? estadosEn;
  final OnDaySelected onDaySelected;
  final ValueChanged<DateTime> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final fechas = MaterialLocalizations.of(context);
    final desde = inicio;
    final hasta = seleccionado;
    return TableCalendar<void>(
      locale: Localizations.localeOf(context).languageCode,
      firstDay: primerDiaTareas,
      lastDay: ultimoDiaTareas,
      focusedDay: enfoque,
      currentDay: hoy,
      startingDayOfWeek: StartingDayOfWeek.monday,
      availableGestures: AvailableGestures.horizontalSwipe,
      rangeSelectionMode: RangeSelectionMode.disabled,
      rowHeight: 46,
      daysOfWeekHeight: 28,
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
        titleTextFormatter:
            (date, _) => fechas.formatMonthYear(date).toUpperCase(),
        titleTextStyle: const TextStyle(
          color: verdeCalendario,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
        leftChevronIcon: const Icon(Icons.chevron_left, color: verdeCalendario),
        rightChevronIcon: const Icon(
          Icons.chevron_right,
          color: verdeCalendario,
        ),
        leftChevronMargin: EdgeInsets.zero,
        rightChevronMargin: EdgeInsets.zero,
      ),
      calendarStyle: const CalendarStyle(outsideDaysVisible: false),
      calendarBuilders: CalendarBuilders(
        dowBuilder:
            (context, dia) =>
                Center(child: EtiquetaDiaTareas(indice: dia.weekday - 1)),
        prioritizedBuilder: (context, dia, _) {
          final fecha = diaCivil(dia);
          return CasillaDiaTareas(
            dia: fecha,
            seleccionado: isSameDay(fecha, hasta) || isSameDay(fecha, desde),
            hoy: isSameDay(fecha, hoy),
            habilitado: desde == null || !fecha.isBefore(desde),
            enPeriodo:
                desde != null &&
                hasta != null &&
                fecha.isAfter(desde) &&
                fecha.isBefore(hasta),
            estados: estadosEn?.call(fecha) ?? const {},
          );
        },
      ),
      selectedDayPredicate: (dia) => isSameDay(dia, seleccionado),
      enabledDayPredicate:
          (dia) => desde == null || !diaCivil(dia).isBefore(desde),
      onPageChanged: onPageChanged,
      onDaySelected: onDaySelected,
    );
  }
}

class EtiquetaDiaTareas extends StatelessWidget {
  const EtiquetaDiaTareas({super.key, required this.indice});

  final int indice;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      diasSemanaTareas[indice],
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: indice >= 5 ? verdeCalendario : const Color(0xFF536255),
      ),
    ),
  );
}

class CasillaDiaTareas extends StatelessWidget {
  const CasillaDiaTareas({
    super.key,
    required this.dia,
    required this.seleccionado,
    required this.hoy,
    this.habilitado = true,
    this.enPeriodo = false,
    this.estados = const {},
  });

  final DateTime dia;
  final bool seleccionado;
  final bool hoy;
  final bool habilitado;
  final bool enPeriodo;
  final Set<EstadoTarea> estados;

  @override
  Widget build(BuildContext context) {
    final colores = [
      for (final estado in EstadoTarea.values)
        if (estados.contains(estado)) estado.fondo,
    ];
    final fechas = MaterialLocalizations.of(context);
    final etiqueta = [
      fechas.formatFullDate(dia),
      if (hoy) 'Hoy',
      for (final estado in estados) estado.label,
    ].join(', ');
    final acento = seleccionado && colores.isEmpty;
    return Semantics(
      label: etiqueta,
      selected: seleccionado,
      enabled: habilitado,
      button: true,
      excludeSemantics: true,
      child: Container(
        key: ValueKey(dia),
        margin: const EdgeInsets.all(2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              colores.isNotEmpty
                  ? colores.first
                  : acento
                  ? verdeCalendario
                  : enPeriodo
                  ? EstadoTarea.completada.fondo
                  : habilitado
                  ? Colors.white
                  : fondoCalendario,
          gradient:
              colores.length > 1
                  ? LinearGradient(
                    colors: [
                      for (final color in colores) ...[color, color],
                    ],
                    stops: [
                      for (var i = 0; i < colores.length; i++) ...[
                        i / colores.length,
                        (i + 1) / colores.length,
                      ],
                    ],
                  )
                  : null,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: seleccionado || hoy ? verdeCalendario : bordeCalendario,
            width: seleccionado ? 2 : 1,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            fechas.formatDecimal(dia.day),
            style: TextStyle(
              fontSize: 15,
              color:
                  acento
                      ? Colors.white
                      : habilitado
                      ? const Color(0xFF203528)
                      : const Color(0xFF707970),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
