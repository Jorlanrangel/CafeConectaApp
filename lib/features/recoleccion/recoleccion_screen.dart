import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/formateador_numero_colombia.dart';
import '../../core/formatos_colombia.dart';

import '../../fincas/finca_model.dart';
import '../../fincas/lote_model.dart';
import 'cosecha_model.dart';
import 'cosechas_pendientes_panel.dart';
import 'recoleccion_service.dart';
import 'recoleccion_widgets.dart';
import 'trabajador_model.dart';
import 'trabajadores_dialogos.dart';
import 'ver_recoleccion_screen.dart';

class RecoleccionScreen extends StatefulWidget {
  const RecoleccionScreen({super.key, this.datos = const RecoleccionService()});

  final RecoleccionService datos;

  @override
  State<RecoleccionScreen> createState() => _RecoleccionScreenState();
}

class _RecoleccionScreenState extends State<RecoleccionScreen> {
  final _kilos = TextEditingController();
  final _buscar = TextEditingController();
  final _campoFinca = GlobalKey();
  final _campoLote = GlobalKey();
  final _campoTrabajador = GlobalKey();
  final _campoKilos = GlobalKey();
  GlobalKey? _campoConError;
  final _altasPorMostrar = <String, TrabajadorModel>{};

  StreamSubscription<List<FincaModel>>? _fincasSub;
  StreamSubscription<List<LoteModel>>? _lotesSub;
  StreamSubscription<List<TrabajadorModel>>? _trabajadoresSub;
  List<FincaModel> _fincas = [];
  List<LoteModel> _lotes = [];
  List<TrabajadorModel> _trabajadores = [];
  String? _fincaId;
  String? _loteId;
  String? _trabajadorId;
  int _versionFinca = 0;
  bool _cargandoFincas = true;
  bool _cargandoLotes = false;
  bool _cargandoTrabajadores = false;
  bool _errorFincas = false;
  bool _errorLotes = false;
  bool _errorTrabajadores = false;
  bool _gestionando = false;
  bool _guardandoCosecha = false;

  bool get _ocupado => _gestionando || _guardandoCosecha;

  @override
  void initState() {
    super.initState();
    _escucharFincas();
  }

  @override
  void dispose() {
    _fincasSub?.cancel();
    _lotesSub?.cancel();
    _trabajadoresSub?.cancel();
    _kilos.dispose();
    _buscar.dispose();
    super.dispose();
  }

  void _escucharFincas() {
    _fincasSub?.cancel();
    setState(() {
      _cargandoFincas = true;
      _errorFincas = false;
    });
    _fincasSub = widget.datos.obtenerFincas().listen(
      (fincas) {
        if (!mounted) return;
        setState(() {
          _fincas = fincas.where((finca) => finca.id != null).toList();
          _cargandoFincas = false;
          _errorFincas = false;
        });
        if (_fincaId != null && !_fincas.any((finca) => finca.id == _fincaId)) {
          _seleccionarFinca(null);
        }
      },
      onError: (Object _) {
        if (mounted) {
          setState(() {
            _cargandoFincas = false;
            _errorFincas = true;
          });
        }
      },
    );
  }

  void _seleccionarFinca(String? id) {
    if (_fincaId == id) return;
    _lotesSub?.cancel();
    _trabajadoresSub?.cancel();
    final version = ++_versionFinca;
    setState(() {
      _fincaId = id;
      _loteId = null;
      _trabajadorId = null;
      if (_campoConError != _campoKilos) _campoConError = null;
      _lotes = [];
      _trabajadores = [];
      _altasPorMostrar.clear();
      _buscar.clear();
      _cargandoLotes = id != null;
      _cargandoTrabajadores = id != null;
      _errorLotes = false;
      _errorTrabajadores = false;
    });
    if (id != null) {
      _escucharLotes(id, version);
      _escucharTrabajadores(id, version);
    }
  }

  void _escucharLotes(String id, int version) {
    _lotesSub?.cancel();
    setState(() {
      _cargandoLotes = true;
      _errorLotes = false;
    });
    _lotesSub = widget.datos
        .obtenerLotes(id)
        .listen(
          (lotes) {
            if (!mounted || version != _versionFinca) return;
            setState(() {
              _lotes = lotes;
              if (!_lotes.any((lote) => lote.id == _loteId)) _loteId = null;
              _cargandoLotes = false;
              _errorLotes = false;
            });
          },
          onError: (Object _) {
            if (!mounted || version != _versionFinca) return;
            setState(() {
              _cargandoLotes = false;
              _errorLotes = true;
            });
          },
        );
  }

  void _escucharTrabajadores(String id, int version) {
    _trabajadoresSub?.cancel();
    setState(() {
      _cargandoTrabajadores = true;
      _errorTrabajadores = false;
    });
    _trabajadoresSub = widget.datos
        .obtenerTrabajadoresPorFinca(id)
        .listen(
          (lista) {
            if (!mounted || version != _versionFinca) return;
            setState(() {
              for (final trabajador in lista) {
                _altasPorMostrar.remove(trabajador.id);
              }
              _trabajadores = [...lista, ..._altasPorMostrar.values];
              if (!_trabajadores.any(
                (trabajador) => trabajador.id == _trabajadorId,
              )) {
                _trabajadorId = null;
              }
              _cargandoTrabajadores = false;
              _errorTrabajadores = false;
            });
          },
          onError: (Object _) {
            if (!mounted || version != _versionFinca) return;
            setState(() {
              _cargandoTrabajadores = false;
              _errorTrabajadores = true;
            });
          },
        );
  }

  Future<void> _agregarTrabajador() async {
    if (_ocupado || _fincas.isEmpty) return;
    setState(() => _gestionando = true);
    try {
      final alta = await showDialog<TrabajadorModel>(
        context: context,
        barrierDismissible: false,
        builder:
            (_) => AgregarTrabajadorDialogo(
              fincas: _fincas,
              fincaInicial: _fincaId,
              datos: widget.datos,
            ),
      );
      if (!mounted || alta == null) return;
      if (_fincas.any((finca) => finca.id == alta.fincaId)) {
        _seleccionarFinca(alta.fincaId);
        setState(() {
          final id = alta.id!;
          if (!_trabajadores.any((trabajador) => trabajador.id == id)) {
            _altasPorMostrar[id] = alta;
            _trabajadores = [..._trabajadores, alta];
          }
          _trabajadorId = id;
          _buscar.clear();
        });
      }
      _mensaje('Trabajador registrado en ${alta.fincaNombre}.');
    } finally {
      if (mounted) setState(() => _gestionando = false);
    }
  }

  Future<void> _eliminarTrabajador(TrabajadorModel trabajador) async {
    if (_ocupado || trabajador.id == null) return;
    setState(() => _gestionando = true);
    try {
      final revisado = await showDialog<PendientesTrabajador>(
        context: context,
        builder:
            (_) => EliminarTrabajadorDialogo(
              trabajador: trabajador,
              datos: widget.datos,
            ),
      );
      if (!mounted || revisado == null) return;
      await widget.datos.eliminarTrabajador(revisado);
      if (!mounted) return;
      setState(() {
        _altasPorMostrar.remove(trabajador.id);
        _trabajadores =
            _trabajadores.where((item) => item.id != trabajador.id).toList();
        if (_trabajadorId == trabajador.id) _trabajadorId = null;
      });
      _mensaje('Trabajador eliminado.');
    } catch (error) {
      if (mounted) {
        _mensaje(
          mensajeRecoleccion(
            error,
            'No se pudo eliminar el trabajador. Inténtalo de nuevo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _gestionando = false);
    }
  }

  Future<void> _registrarCosecha(FincaModel? finca, LoteModel? lote) async {
    if (_ocupado) return;
    if (finca == null || _cargandoFincas || _errorFincas) {
      _mostrarErrorEn(_campoFinca);
      return;
    }
    if (lote == null || _cargandoLotes || _errorLotes) {
      _mostrarErrorEn(_campoLote);
      return;
    }
    final trabajador =
        _trabajadores.where((item) => item.id == _trabajadorId).firstOrNull;
    if (trabajador == null || trabajador.id == null) {
      _mostrarErrorEn(_campoTrabajador);
      return;
    }
    final kilos = leerNumeroColombia(_kilos.text);
    if (_errorPeso(_kilos.text, kilos) != null || kilos == null) {
      _mostrarErrorEn(_campoKilos);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _campoConError = null;
      _guardandoCosecha = true;
    });
    try {
      await widget.datos.guardarCosecha(
        CosechaModel(
          fincaId: finca.id!,
          fincaNombre: finca.nombre,
          loteId: lote.id!,
          loteNombre: lote.nombre,
          trabajadorId: trabajador.id!,
          trabajadorNombre: trabajador.nombre,
          kilos: kilos,
          fecha: DateTime.now(),
        ),
      );
      if (!mounted) return;
      _kilos.clear();
      setState(() => _trabajadorId = null);
      _mensaje(
        widget.datos.cola == null
            ? 'Cosecha registrada.'
            : 'Cosecha guardada en el dispositivo.',
      );
    } catch (error) {
      if (mounted) {
        _mensaje(
          mensajeRecoleccion(
            error,
            'No se pudo guardar la cosecha. Inténtalo de nuevo.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardandoCosecha = false);
    }
  }

  static String? _errorPeso(String texto, double? peso) {
    if (texto.trim().isEmpty) return 'Ingresa los kilos recolectados.';
    if (peso == null || !peso.isFinite) {
      return 'Ingresa un peso válido en kilos.';
    }
    if (peso <= 0) return 'El peso debe ser mayor a 0 kg.';
    if (peso > 999) return 'El peso máximo por registro es de 999 kg.';
    return null;
  }

  void _mostrarErrorEn(GlobalKey campo) {
    FocusScope.of(context).unfocus();
    setState(() => _campoConError = campo);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _campoConError != campo) return;
      final destino = campo.currentContext;
      if (destino == null) return;
      unawaited(
        Scrollable.ensureVisible(
          destino,
          alignment: 0.08,
          duration:
              MediaQuery.of(context).disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  void _limpiarErrorEn(GlobalKey campo) {
    if (_campoConError == campo) _campoConError = null;
  }

  void _mensaje(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));

  @override
  Widget build(BuildContext context) {
    final finca = _fincas.where((finca) => finca.id == _fincaId).firstOrNull;
    final lote = _lotes.where((lote) => lote.id == _loteId).firstOrNull;
    return Scaffold(
      backgroundColor: recoleccionFondo,
      appBar: AppBar(
        backgroundColor: recoleccionFondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: recoleccionTinta,
        title: const Text(
          'Recolección',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Ver recolección',
            icon: const Icon(Icons.history_rounded, color: recoleccionVerde),
            onPressed:
                () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const VerRecoleccionScreen(),
                  ),
                ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelRecoleccion(
                    color: recoleccionVerde,
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 24,
                          foregroundColor: recoleccionVerde,
                          backgroundColor: recoleccionHoja,
                          child: Icon(Icons.shopping_basket_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Registrar cosecha',
                            style: Theme.of(
                              context,
                            ).textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.datos.cola case final cola?)
                    CosechasPendientesPanel(cola: cola),
                  const SizedBox(height: 12),
                  _ubicacion(finca, lote),
                  const SizedBox(height: 12),
                  _panelTrabajadores(finca),
                  const SizedBox(height: 12),
                  PanelRecoleccion(
                    key: _campoKilos,
                    child: TextFormField(
                      controller: _kilos,
                      enabled: !_ocupado,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [
                        FormateadorNumeroColombia(maxEnteros: 8),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Kilos recolectados',
                        prefixIcon: const Icon(Icons.scale_outlined),
                        suffixText: 'kg',
                        errorMaxLines: 3,
                        errorText:
                            _campoConError == _campoKilos
                                ? _errorPeso(
                                  _kilos.text,
                                  leerNumeroColombia(_kilos.text),
                                )
                                : null,
                      ),
                      onChanged: (_) {
                        if (_campoConError == _campoKilos) {
                          setState(() {});
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: recoleccionVerde,
                      minimumSize: const Size(0, 50),
                    ),
                    onPressed:
                        _ocupado ? null : () => _registrarCosecha(finca, lote),
                    icon:
                        _guardandoCosecha
                            ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.check_rounded),
                    label: Text(
                      _guardandoCosecha ? 'Registrando…' : 'Guardar cosecha',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ubicacion(FincaModel? finca, LoteModel? lote) => PanelRecoleccion(
    key: _campoFinca,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TituloRecoleccion('Finca y lote', Icons.landscape_outlined),
        const SizedBox(height: 12),
        if (_cargandoFincas)
          const EstadoRecoleccion('Cargando fincas…', cargando: true)
        else if (_errorFincas)
          EstadoRecoleccion(
            'No se pudieron cargar las fincas.',
            reintentar: _escucharFincas,
          )
        else if (_fincas.isEmpty)
          const EstadoRecoleccion(
            'No hay fincas disponibles en el dispositivo. Abre esta sección con conexión para cargarlas.',
          )
        else ...[
          DropdownButtonFormField<String>(
            key: ValueKey(('finca', finca?.id)),
            value: finca?.id,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Finca',
              errorMaxLines: 3,
              errorText:
                  _campoConError == _campoFinca && finca == null
                      ? 'Selecciona una finca para registrar la cosecha.'
                      : null,
            ),
            items: [
              for (final finca in _fincas)
                DropdownMenuItem(
                  value: finca.id,
                  child: Text(finca.nombre, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _ocupado ? null : _seleccionarFinca,
          ),
          if (finca != null) ...[
            const SizedBox(height: 10),
            KeyedSubtree(key: _campoLote, child: _selectorLote(finca, lote)),
          ],
        ],
      ],
    ),
  );

  Widget _selectorLote(FincaModel finca, LoteModel? lote) {
    if (_cargandoLotes) {
      return const EstadoRecoleccion('Cargando lotes…', cargando: true);
    }
    if (_errorLotes) {
      return EstadoRecoleccion(
        'No se pudieron cargar los lotes.',
        reintentar: () => _escucharLotes(finca.id!, _versionFinca),
      );
    }
    if (_lotes.isEmpty) {
      return const EstadoRecoleccion(
        'No hay lotes disponibles. Si ya los creaste, abre esta finca con conexión para cargarlos.',
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey(('lote', finca.id, lote?.id)),
      value: lote?.id,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Lote',
        errorMaxLines: 3,
        errorText:
            _campoConError == _campoLote && lote == null
                ? 'Selecciona un lote de esta finca.'
                : null,
      ),
      items: [
        for (final lote in _lotes)
          DropdownMenuItem(
            value: lote.id,
            child: Text(lote.nombre, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged:
          _ocupado
              ? null
              : (id) => setState(() {
                _loteId = id;
                _limpiarErrorEn(_campoLote);
              }),
    );
  }

  Widget _panelTrabajadores(FincaModel? finca) {
    final consulta = _buscar.text.trim().toLowerCase();
    final resultados =
        _trabajadores
            .where(
              (trabajador) =>
                  trabajador.nombre.toLowerCase().contains(consulta),
            )
            .toList();
    final indiceSeleccionado = resultados.indexWhere(
      (trabajador) => trabajador.id == _trabajadorId,
    );
    if (indiceSeleccionado > 0) {
      resultados.insert(0, resultados.removeAt(indiceSeleccionado));
    }
    return PanelRecoleccion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            key: _campoTrabajador,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TituloRecoleccion('Trabajadores', Icons.groups_outlined),
              if (_campoConError == _campoTrabajador &&
                  _trabajadores.isNotEmpty &&
                  _trabajadorId == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: const Text(
                      'Selecciona un trabajador para registrar la cosecha.',
                      style: TextStyle(color: recoleccionRojo),
                    ),
                  ),
                ),
            ],
          ),
          if (_fincas.isNotEmpty && !_errorFincas)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _ocupado ? null : _agregarTrabajador,
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Agregar trabajador'),
              ),
            )
          else
            const SizedBox(height: 10),
          if (finca == null)
            const EstadoRecoleccion(
              'Selecciona una finca para ver sus trabajadores.',
            )
          else ...[
            if (_errorTrabajadores) ...[
              EstadoRecoleccion(
                'No se pudo actualizar la lista de trabajadores.',
                reintentar:
                    () => _escucharTrabajadores(finca.id!, _versionFinca),
              ),
              const SizedBox(height: 8),
            ],
            if (_cargandoTrabajadores && _trabajadores.isEmpty)
              const EstadoRecoleccion('Cargando trabajadores…', cargando: true)
            else if (_trabajadores.isEmpty && !_errorTrabajadores)
              const EstadoRecoleccion(
                'No hay trabajadores disponibles. Si ya los registraste, abre esta finca con conexión para cargarlos.',
              )
            else if (_trabajadores.isNotEmpty) ...[
              TextField(
                controller: _buscar,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Buscar trabajador',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon:
                      consulta.isEmpty
                          ? null
                          : IconButton(
                            tooltip: 'Borrar búsqueda',
                            onPressed: () => setState(_buscar.clear),
                            icon: const Icon(Icons.close),
                          ),
                ),
              ),
              const SizedBox(height: 8),
              if (resultados.isEmpty)
                const EstadoRecoleccion('No hay trabajadores con ese nombre.')
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 270),
                  child: ListView.separated(
                    key: ValueKey(_trabajadorId),
                    primary: false,
                    shrinkWrap: true,
                    itemCount: resultados.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder:
                        (context, indice) =>
                            _filaTrabajador(resultados[indice]),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _filaTrabajador(TrabajadorModel trabajador) {
    final nombre = nombreTrabajadorRecoleccion(trabajador.nombre);
    final seleccionado = trabajador.id == _trabajadorId;
    return Material(
      color: seleccionado ? recoleccionHoja : recoleccionFondo,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 10, right: 4),
        leading: CircleAvatar(
          backgroundColor: seleccionado ? recoleccionVerde : Colors.white,
          foregroundColor: seleccionado ? Colors.white : recoleccionVerde,
          child: Icon(
            seleccionado ? Icons.check_rounded : Icons.person_outline,
          ),
        ),
        title: Text(
          nombre,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle:
            seleccionado ? const Text('Seleccionado para la cosecha') : null,
        selected: seleccionado,
        onTap:
            _ocupado
                ? null
                : () {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _trabajadorId = trabajador.id;
                    _limpiarErrorEn(_campoTrabajador);
                  });
                },
        trailing: PopupMenuButton<bool>(
          tooltip: 'Opciones de $nombre',
          enabled: !_ocupado && trabajador.id != null,
          onSelected: (_) => _eliminarTrabajador(trabajador),
          itemBuilder:
              (_) => const [
                PopupMenuItem(value: true, child: Text('Eliminar trabajador')),
              ],
        ),
      ),
    );
  }
}
