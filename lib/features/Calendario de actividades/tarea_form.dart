import 'package:flutter/material.dart';

import '../../fincas/finca_model.dart';
import '../../fincas/lote_service.dart';
import 'selector_periodo_tarea.dart';
import 'tarea.dart';
import 'tareas_service.dart';

class TareaForm extends StatefulWidget {
  const TareaForm({
    super.key,
    required this.fincas,
    required this.service,
    required this.fechaInicial,
    this.tarea,
  });

  final List<FincaModel> fincas;
  final TareasService service;
  final DateTime fechaInicial;
  final Tarea? tarea;

  @override
  State<TareaForm> createState() => _TareaFormState();
}

class _TareaFormState extends State<TareaForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _titulo;
  late final TextEditingController _descripcion;
  late final TextEditingController _tipo;
  String? _fincaId;
  String? _loteId;
  final _responsables = <String, String>{};
  DateTimeRange? _periodo;
  Map<String, String> _lotes = {};
  Map<String, String> _trabajadores = {};
  bool _cargando = false;
  bool _error = false;
  bool _guardando = false;
  int _solicitudFinca = 0;

  @override
  void initState() {
    super.initState();
    final tarea = widget.tarea;
    _titulo = TextEditingController(text: tarea?.titulo);
    _descripcion = TextEditingController(text: tarea?.descripcion);
    _tipo = TextEditingController(text: tarea?.tipo);
    if (tarea != null) {
      _periodo = DateTimeRange(start: tarea.inicio, end: tarea.fin);
      if (widget.fincas.any((finca) => finca.id == tarea.fincaId)) {
        _fincaId = tarea.fincaId;
        _loteId = tarea.loteId;
        _responsables.addAll(tarea.responsables);
        _cargarFinca(tarea.fincaId);
      }
    }
  }

  @override
  void dispose() {
    _titulo.dispose();
    _descripcion.dispose();
    _tipo.dispose();
    super.dispose();
  }

  Future<void> _cargarFinca(String fincaId) async {
    final solicitud = ++_solicitudFinca;
    setState(() {
      _cargando = true;
      _error = false;
    });
    try {
      final (lotes, trabajadores) =
          await (
            LoteService.obtenerLotes(fincaId).first,
            widget.service.trabajadores(fincaId),
          ).wait;
      if (!mounted || solicitud != _solicitudFinca) return;
      setState(() {
        _lotes = {
          for (final lote in lotes)
            if (lote.id != null) lote.id!: lote.nombre,
        };
        _trabajadores = trabajadores;
        if (!_lotes.containsKey(_loteId)) _loteId = null;
        _trabajadores.addEntries(
          _responsables.entries.where(
            (entry) =>
                entry.key != responsablePropio &&
                !_trabajadores.containsKey(entry.key),
          ),
        );
        _cargando = false;
      });
    } catch (_) {
      if (!mounted || solicitud != _solicitudFinca) return;
      setState(() {
        _cargando = false;
        _error = true;
      });
    }
  }

  Future<void> _guardarTarea() async {
    if (_guardando || !_form.currentState!.validate()) return;
    final finca = widget.fincas.firstWhere((finca) => finca.id == _fincaId);
    final tarea = Tarea(
      id: widget.tarea?.id,
      fincaId: _fincaId!,
      finca: finca.nombre,
      loteId: _loteId!,
      lote: _lotes[_loteId]!,
      responsables: Map.of(_responsables),
      inicio: diaCivil(_periodo!.start),
      fin: diaCivil(_periodo!.end),
      titulo: _titulo.text.trim(),
      descripcion: _descripcion.text.trim(),
      tipo: _tipo.text.trim(),
      completada: widget.tarea?.completada ?? false,
    );
    setState(() => _guardando = true);
    try {
      final id = await widget.service.guardar(tarea);
      if (mounted) Navigator.of(context).pop((id, tarea));
    } catch (_) {
      if (mounted) {
        setState(() => _guardando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar la tarea. Inténtalo de nuevo.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tarea == null ? 'Nueva tarea' : 'Editar tarea'),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                value: _fincaId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '1. Finca'),
                items: [
                  for (final finca in widget.fincas.where(
                    (finca) => finca.id != null,
                  ))
                    DropdownMenuItem(
                      value: finca.id,
                      child: Text(
                        finca.nombre,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id == null || id == _fincaId) return;
                  setState(() {
                    _fincaId = id;
                    _loteId = null;
                    _lotes = {};
                    _trabajadores = {};
                    _responsables.clear();
                  });
                  _cargarFinca(id);
                },
                validator:
                    (value) => value == null ? 'Selecciona una finca' : null,
              ),
              const SizedBox(height: 12),
              if (_cargando) const LinearProgressIndicator(),
              if (_error)
                TextButton(
                  onPressed: () => _cargarFinca(_fincaId!),
                  child: const Text(
                    'No se pudieron cargar los datos. Reintentar',
                  ),
                ),
              DropdownButtonFormField<String>(
                key: ValueKey((_fincaId, _lotes.length)),
                value: _lotes.containsKey(_loteId) ? _loteId : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: '2. Lote',
                  helperText:
                      _fincaId != null &&
                              !_cargando &&
                              !_error &&
                              _lotes.isEmpty
                          ? 'Registra un lote en esta finca para continuar.'
                          : null,
                ),
                items: [
                  for (final lote in _lotes.entries)
                    DropdownMenuItem(
                      value: lote.key,
                      child: Text(lote.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged:
                    _lotes.isEmpty
                        ? null
                        : (id) => setState(() => _loteId = id),
                validator:
                    (value) => value == null ? 'Selecciona un lote' : null,
              ),
              const SizedBox(height: 16),
              const Text(
                '3. Responsables',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              FormField<bool>(
                validator:
                    (_) =>
                        _responsables.isEmpty
                            ? 'Selecciona al menos un responsable'
                            : null,
                builder:
                    (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final persona
                                in <String, String>{
                                  responsablePropio: 'Yo mismo',
                                  ..._trabajadores,
                                }.entries)
                              FilterChip(
                                label: Text(persona.value),
                                selected: _responsables.containsKey(
                                  persona.key,
                                ),
                                onSelected:
                                    _loteId == null
                                        ? null
                                        : (selected) {
                                          setState(() {
                                            if (selected) {
                                              if (persona.key ==
                                                  responsablePropio) {
                                                _responsables.clear();
                                              } else {
                                                _responsables.remove(
                                                  responsablePropio,
                                                );
                                              }
                                              _responsables[persona.key] =
                                                  persona.value;
                                            } else {
                                              _responsables.remove(persona.key);
                                            }
                                          });
                                          field.didChange(
                                            _responsables.isNotEmpty,
                                          );
                                        },
                              ),
                          ],
                        ),
                        if (field.hasError)
                          Text(
                            field.errorText!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
              ),
              const SizedBox(height: 12),
              SelectorPeriodoTarea(
                fechaInicial: widget.fechaInicial,
                periodoInicial: _periodo,
                onChanged: (periodo) => _periodo = periodo,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titulo,
                decoration: const InputDecoration(labelText: '5. Título'),
                maxLength: 100,
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Escribe el título de la tarea'
                            : null,
              ),
              TextFormField(
                controller: _descripcion,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tipo,
                decoration: const InputDecoration(
                  labelText: 'Tipo (opcional)',
                  hintText: 'Poda, abonado…',
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed:
                    _cargando || _error || _guardando ? null : _guardarTarea,
                child: Text(
                  _guardando
                      ? 'Guardando…'
                      : widget.tarea == null
                      ? 'Agregar tarea'
                      : 'Guardar cambios',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
