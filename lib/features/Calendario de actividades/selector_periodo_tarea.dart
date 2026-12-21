import 'package:flutter/material.dart';

import 'cuadricula_tareas.dart';
import 'tarea.dart';

class SelectorPeriodoTarea extends StatefulWidget {
  const SelectorPeriodoTarea({
    super.key,
    required this.fechaInicial,
    required this.onChanged,
    this.periodoInicial,
  });

  final DateTime fechaInicial;
  final DateTimeRange? periodoInicial;
  final ValueChanged<DateTimeRange> onChanged;

  @override
  State<SelectorPeriodoTarea> createState() => _SelectorPeriodoTareaState();
}

class _SelectorPeriodoTareaState extends State<SelectorPeriodoTarea> {
  bool _abierto = false;
  DateTime? _inicio;
  DateTime? _dia;
  late DateTime _enfoque;

  void _abrir(DateTimeRange? periodo) {
    setState(() {
      _abierto = true;
      _inicio = null;
      _dia = periodo?.start;
      _enfoque = periodo?.start ?? widget.fechaInicial;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _abierto) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 200),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final fechas = MaterialLocalizations.of(context);
    final inicio = _inicio;
    final dia = _dia;
    return FormField<DateTimeRange>(
      initialValue: widget.periodoInicial,
      validator: (periodo) {
        if (_abierto) return 'Confirma las fechas para continuar.';
        if (periodo == null) return 'Selecciona el periodo.';
        return null;
      },
      builder: (field) {
        final periodo = field.value;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: fondoCalendario,
                border: Border.all(color: bordeCalendario),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Periodo de la tarea',
                      style: tema.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_abierto) ...[
                      Text(
                        inicio == null
                            ? 'Selecciona la fecha de inicio'
                            : 'Selecciona la fecha de finalización',
                        style: const TextStyle(
                          color: verdeCalendario,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (inicio != null)
                        Text('Inicio  ·  ${fechas.formatCompactDate(inicio)}'),
                      CuadriculaTareas(
                        enfoque: _enfoque,
                        hoy: hoyBogota(),
                        seleccionado: dia,
                        inicio: inicio,
                        onPageChanged: (fecha) => _enfoque = fecha,
                        onDaySelected:
                            (fecha, enfoque) => setState(() {
                              _dia = diaCivil(fecha);
                              _enfoque = enfoque;
                            }),
                      ),
                      const SizedBox(height: 8),
                      if (dia != null) Text(fechas.formatFullDate(dia)),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () {
                              setState(() {
                                if (inicio == null) {
                                  _abierto = false;
                                } else {
                                  _inicio = null;
                                  _dia = _enfoque = inicio;
                                }
                              });
                              if (field.hasError) field.validate();
                            },
                            child: Text(
                              inicio == null ? 'Cancelar' : 'Volver al inicio',
                            ),
                          ),
                          FilledButton(
                            onPressed:
                                dia == null
                                    ? null
                                    : () {
                                      if (inicio == null) {
                                        setState(() {
                                          _inicio = _enfoque = dia;
                                          _dia = null;
                                        });
                                        return;
                                      }
                                      final elegido = DateTimeRange(
                                        start: inicio,
                                        end: dia,
                                      );
                                      setState(() => _abierto = false);
                                      field.didChange(elegido);
                                      if (field.hasError) field.validate();
                                      widget.onChanged(elegido);
                                    },
                            child: const Text('Aceptar'),
                          ),
                        ],
                      ),
                    ] else ...[
                      if (periodo != null)
                        Text(
                          '${fechas.formatCompactDate(periodo.start)} – '
                          '${fechas.formatCompactDate(periodo.end)}',
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () => _abrir(periodo),
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(
                            periodo == null
                                ? 'Seleccionar fechas'
                                : 'Cambiar fechas',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 12),
                child: Text(
                  field.errorText!,
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
          ],
        );
      },
    );
  }
}
