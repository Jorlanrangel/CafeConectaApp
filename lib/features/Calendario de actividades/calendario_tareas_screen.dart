import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../fincas/finca_model.dart';
import '../../fincas/finca_service.dart';
import 'cuadricula_tareas.dart';
import 'tarea.dart';
import 'tarea_form.dart';
import 'tareas_service.dart';

class CalendarioTareasScreen extends StatefulWidget {
  const CalendarioTareasScreen({super.key, this.fechaInicial});

  final DateTime? fechaInicial;

  static Route<void> ruta({DateTime? fechaInicial}) => MaterialPageRoute(
    builder:
        (context) => Localizations.override(
          context: context,
          locale: const Locale('es'),
          delegates: GlobalMaterialLocalizations.delegates,
          child: CalendarioTareasScreen(fechaInicial: fechaInicial),
        ),
  );

  @override
  State<CalendarioTareasScreen> createState() => _CalendarioTareasScreenState();
}

class _CalendarioTareasScreenState extends State<CalendarioTareasScreen> {
  late final _service = TareasService();
  late final _tareas = _service.observar();
  late final _fincas = FincaService.obtenerFincas();
  late DateTime _seleccionado = diaCivil(widget.fechaInicial ?? hoyBogota());
  late DateTime _enfoque = _seleccionado;
  String? _finca;
  String? _trabajador;
  EstadoTarea? _estado;
  bool _ocupado = false;

  void _mensaje(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _cambiar(
    Future<void> Function() guardar,
    Future<bool> Function() actualizarAviso,
  ) async {
    setState(() => _ocupado = true);
    try {
      await guardar();
      try {
        final aviso = await actualizarAviso();
        if (mounted && !aviso) {
          _mensaje(
            'Cambio guardado. Activa las notificaciones del dispositivo para recibir el aviso.',
          );
        }
      } catch (_) {
        if (mounted) {
          _mensaje('Cambio guardado. El recordatorio no se pudo actualizar.');
        }
      }
    } catch (_) {
      if (mounted) {
        _mensaje('No se pudo guardar el cambio. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _editar(List<FincaModel> fincas, [Tarea? anterior]) async {
    if (fincas.isEmpty) {
      _mensaje('Registra una finca antes de agregar tareas.');
      return;
    }
    final resultado = await Navigator.of(context).push<(String, Tarea)>(
      MaterialPageRoute(
        builder:
            (context) => Localizations.override(
              context: context,
              locale: const Locale('es'),
              delegates: GlobalMaterialLocalizations.delegates,
              child: TareaForm(
                fincas: fincas,
                service: _service,
                tarea: anterior,
                fechaInicial: _seleccionado,
              ),
            ),
      ),
    );
    if (!mounted || resultado == null) return;
    final (id, tarea) = resultado;
    await _cambiar(() async {
      setState(() {
        _seleccionado = _enfoque = tarea.inicio;
      });
    }, () => RecordatoriosTareas.actualizar(_service.uid, id, tarea));
  }

  Future<void> _eliminar(Tarea tarea) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Eliminar tarea'),
            content: Text('¿Quieres eliminar «${tarea.titulo}»?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
    );
    if (!mounted || confirmed != true) return;
    await _cambiar(() => _service.eliminar(tarea.id!), () async {
      await RecordatoriosTareas.cancelar(_service.uid, tarea.id!);
      return true;
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _fincas,
    builder: (context, fincasSnapshot) {
      final fincas = fincasSnapshot.data ?? [];
      return Scaffold(
        backgroundColor: fondoCalendario,
        appBar: AppBar(title: const Text('Calendario de tareas')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed:
              _ocupado || !fincasSnapshot.hasData
                  ? null
                  : () => _editar(fincas),
          backgroundColor: verdeCalendario,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Nueva tarea'),
        ),
        body:
            fincasSnapshot.hasError
                ? const Center(child: Text('No se pudieron cargar las fincas.'))
                : StreamBuilder<List<Tarea>>(
                  stream: _tareas,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('No se pudieron cargar las tareas.'),
                      );
                    }
                    if (!snapshot.hasData || !fincasSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return _contenido(fincas, snapshot.data!);
                  },
                ),
      );
    },
  );

  Widget _contenido(List<FincaModel> fincas, List<Tarea> tareas) {
    final hoy = hoyBogota();
    final fechas = MaterialLocalizations.of(context);
    final nombresFinca = {
      for (final tarea in tareas) tarea.fincaId: tarea.finca,
      for (final finca in fincas)
        if (finca.id != null) finca.id!: finca.nombre,
    };
    final finca = nombresFinca.containsKey(_finca) ? _finca : null;
    final responsables = {
      for (final tarea in tareas)
        if (finca == null || tarea.fincaId == finca) ...tarea.responsables,
    };
    final trabajador =
        responsables.containsKey(_trabajador) ? _trabajador : null;
    final filtradas =
        tareas
            .where(
              (tarea) =>
                  (finca == null || tarea.fincaId == finca) &&
                  (trabajador == null ||
                      tarea.responsables.containsKey(trabajador)) &&
                  (_estado == null || tarea.estadoEn(hoy) == _estado),
            )
            .toList();
    Set<EstadoTarea> estadosEn(DateTime dia) => {
      for (final tarea in filtradas)
        if (tarea.incluye(dia)) tarea.estadoEn(hoy),
    };
    final seleccionadas = filtradas.where(
      (tarea) => tarea.incluye(_seleccionado),
    );
    final estilo = Theme.of(context).textTheme;
    final inicioSemana = _seleccionado.subtract(
      Duration(days: _seleccionado.weekday - DateTime.monday),
    );
    final semana = [
      for (var i = 0; i < DateTime.daysPerWeek; i++)
        inicioSemana.add(Duration(days: i)),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (_ocupado) const LinearProgressIndicator(),
            _panel(
              Column(
                children: [
                  CuadriculaTareas(
                    enfoque: _enfoque,
                    hoy: hoy,
                    seleccionado: _seleccionado,
                    estadosEn: estadosEn,
                    onPageChanged: (date) => _enfoque = date,
                    onDaySelected:
                        (date, focus) => setState(() {
                          _seleccionado = diaCivil(date);
                          _enfoque = focus;
                        }),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      for (final estado in EstadoTarea.values)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: estado.fondo,
                                border: Border.all(color: estado.acento),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(estado.label, style: estilo.labelSmall),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Agenda del día', style: estilo.titleLarge),
                  Text(
                    fechas.formatFullDate(_seleccionado),
                    style: estilo.bodyMedium?.copyWith(color: verdeCalendario),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final dia in semana)
                        Expanded(
                          child: Column(
                            children: [
                              EtiquetaDiaTareas(indice: dia.weekday - 1),
                              const SizedBox(height: 4),
                              SizedBox(
                                height: 44,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(9),
                                  onTap:
                                      dia.isBefore(primerDiaTareas) ||
                                              dia.isAfter(ultimoDiaTareas)
                                          ? null
                                          : () => setState(() {
                                            _seleccionado = _enfoque = dia;
                                          }),
                                  child: CasillaDiaTareas(
                                    dia: dia,
                                    seleccionado: isSameDay(dia, _seleccionado),
                                    hoy: isSameDay(dia, hoy),
                                    habilitado:
                                        !dia.isBefore(primerDiaTareas) &&
                                        !dia.isAfter(ultimoDiaTareas),
                                    estados: estadosEn(dia),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (seleccionadas.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('No hay tareas para este día.'),
                    ),
                  for (final tarea in seleccionadas)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _tarjeta(tarea, tarea.estadoEn(hoy), fincas),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Filtros', style: estilo.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _filtro(
                        'Finca',
                        finca,
                        nombresFinca,
                        (value) => setState(() {
                          _finca = value;
                          if (!tareas.any(
                            (tarea) =>
                                tarea.fincaId == value &&
                                tarea.responsables.containsKey(_trabajador),
                          )) {
                            _trabajador = null;
                          }
                        }),
                      ),
                      _filtro(
                        'Responsable',
                        trabajador,
                        responsables,
                        (value) => setState(() => _trabajador = value),
                      ),
                      _filtro('Estado', _estado, {
                        for (final estado in EstadoTarea.values)
                          estado: estado.label,
                      }, (value) => setState(() => _estado = value)),
                    ],
                  ),
                  if (finca != null ||
                      trabajador != null ||
                      _estado != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (finca != null)
                          _filtroActivo(nombresFinca[finca]!, () {
                            setState(() => _finca = null);
                          }),
                        if (trabajador != null)
                          _filtroActivo(responsables[trabajador]!, () {
                            setState(() => _trabajador = null);
                          }),
                        if (_estado case final estado?)
                          _filtroActivo(estado.label, () {
                            setState(() => _estado = null);
                          }),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel(Widget child) => Card(
    color: Colors.white,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: bordeCalendario),
    ),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );

  Widget _filtro<T>(
    String nombre,
    T? value,
    Map<T, String> opciones,
    ValueChanged<T> cambiar,
  ) => PopupMenuButton<T>(
    tooltip: 'Filtrar por ${nombre.toLowerCase()}',
    enabled: opciones.isNotEmpty,
    initialValue: value,
    onSelected: cambiar,
    itemBuilder:
        (_) => [
          for (final opcion in opciones.entries)
            CheckedPopupMenuItem(
              value: opcion.key,
              checked: opcion.key == value,
              child: Text(opcion.value),
            ),
        ],
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: value == null ? fondoCalendario : EstadoTarea.completada.fondo,
        border: Border.all(color: bordeCalendario),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            nombre,
            style: TextStyle(
              color: opciones.isEmpty ? Colors.black54 : verdeCalendario,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: verdeCalendario,
          ),
        ],
      ),
    ),
  );

  Widget _filtroActivo(String nombre, VoidCallback quitar) => InputChip(
    label: Text(nombre, overflow: TextOverflow.ellipsis),
    onDeleted: quitar,
    deleteIcon: const Icon(Icons.close, size: 18),
    deleteButtonTooltipMessage: 'Quitar filtro ${nombre.toLowerCase()}',
    backgroundColor: fondoCalendario,
    side: const BorderSide(color: bordeCalendario),
  );

  Widget _tarjeta(Tarea tarea, EstadoTarea estado, List<FincaModel> fincas) {
    final fechas = MaterialLocalizations.of(context);
    final estilo = Theme.of(context).textTheme;
    final periodo =
        isSameDay(tarea.inicio, tarea.fin)
            ? fechas.formatCompactDate(tarea.inicio)
            : '${fechas.formatCompactDate(tarea.inicio)} – '
                '${fechas.formatCompactDate(tarea.fin)}';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          estado.fondo.withValues(alpha: 0.42),
          Colors.white,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: estado.acento, width: 4)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tarea.titulo,
                    style: estilo.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Acciones de ${tarea.titulo}',
                  enabled: !_ocupado,
                  onSelected: (accion) async {
                    switch (accion) {
                      case 'estado':
                        final completada = !tarea.completada;
                        await _cambiar(
                          () => _service.cambiarEstado(tarea.id!, completada),
                          () => RecordatoriosTareas.actualizar(
                            _service.uid,
                            tarea.id!,
                            tarea,
                            completada: completada,
                          ),
                        );
                      case 'editar':
                        await _editar(fincas, tarea);
                      case 'eliminar':
                        await _eliminar(tarea);
                    }
                  },
                  itemBuilder:
                      (_) => [
                        PopupMenuItem(
                          value: 'estado',
                          child: Text(
                            tarea.completada
                                ? 'Reabrir tarea'
                                : 'Marcar completada',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'editar',
                          child: Text('Editar'),
                        ),
                        const PopupMenuItem(
                          value: 'eliminar',
                          child: Text('Eliminar'),
                        ),
                      ],
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: estado.fondo,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      estado.label,
                      style: estilo.labelMedium?.copyWith(
                        color: estado.acento,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (tarea.tipo.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(tarea.tipo, style: estilo.labelMedium),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _detalleTarea(Icons.event_outlined, periodo),
            _detalleTarea(
              Icons.place_outlined,
              '${tarea.finca} · ${tarea.lote}',
            ),
            _detalleTarea(
              Icons.people_outline,
              tarea.responsables.values.join(', '),
            ),
            if (tarea.descripcion.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(tarea.descripcion, style: estilo.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detalleTarea(IconData icono, String detalle) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 17, color: const Color(0xFF536255)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(detalle, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    ),
  );
}
