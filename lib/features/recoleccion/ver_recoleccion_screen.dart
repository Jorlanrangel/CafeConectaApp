import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../fincas/finca_model.dart';
import '../../fincas/finca_service.dart';
import '../liquidacion/liquidacion.dart' show normalizarBusqueda;
import 'cosecha_model.dart';
import 'panel_resumen_recoleccion.dart';
import 'recoleccion_service.dart';
import 'recoleccion_widgets.dart';
import 'resumen_recoleccion.dart';

class VerRecoleccionScreen extends StatefulWidget {
  const VerRecoleccionScreen({super.key});

  @override
  State<VerRecoleccionScreen> createState() => _VerRecoleccionScreenState();
}

class _VerRecoleccionScreenState extends State<VerRecoleccionScreen> {
  late final _autenticado = FirebaseAuth.instance.currentUser != null;
  late Stream<List<FincaModel>> _fincas = FincaService.obtenerFincas();
  late Stream<List<CosechaModel>> _cosechas =
      RecoleccionService.obtenerCosechas();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: recoleccionFondo,
    appBar: AppBar(
      backgroundColor: recoleccionFondo,
      surfaceTintColor: Colors.transparent,
      foregroundColor: recoleccionTinta,
      title: const Text(
        'Ver recolección',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child:
              !_autenticado
                  ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: PanelRecoleccion(
                      child: EstadoRecoleccion(
                        'Inicia sesión para ver las recolecciones.',
                      ),
                    ),
                  )
                  : StreamBuilder<List<CosechaModel>>(
                    stream: _cosechas,
                    builder: (context, cosechas) {
                      if (!cosechas.hasData || cosechas.hasError) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: PanelRecoleccion(
                            child:
                                cosechas.hasError
                                    ? EstadoRecoleccion(
                                      'No se pudieron cargar las recolecciones pendientes.',
                                      reintentar:
                                          () => setState(
                                            () =>
                                                _cosechas =
                                                    RecoleccionService.obtenerCosechas(),
                                          ),
                                    )
                                    : const EstadoRecoleccion(
                                      'Cargando recolecciones pendientes…',
                                      cargando: true,
                                    ),
                          ),
                        );
                      }
                      return StreamBuilder<List<FincaModel>>(
                        stream: _fincas,
                        builder:
                            (context, fincas) => ContenidoVerRecoleccion(
                              fincas: fincas.data ?? [],
                              cosechas: cosechas.data!,
                              aviso:
                                  fincas.hasError
                                      ? PanelRecoleccion(
                                        child: EstadoRecoleccion(
                                          'No se pudo cargar el filtro de fincas.',
                                          reintentar:
                                              () => setState(
                                                () =>
                                                    _fincas =
                                                        FincaService.obtenerFincas(),
                                              ),
                                        ),
                                      )
                                      : null,
                            ),
                      );
                    },
                  ),
        ),
      ),
    ),
  );
}

class ContenidoVerRecoleccion extends StatefulWidget {
  const ContenidoVerRecoleccion({
    super.key,
    required this.fincas,
    required this.cosechas,
    this.aviso,
  });

  final List<FincaModel> fincas;
  final List<CosechaModel> cosechas;
  final Widget? aviso;

  @override
  State<ContenidoVerRecoleccion> createState() =>
      _ContenidoVerRecoleccionState();
}

class _ContenidoVerRecoleccionState extends State<ContenidoVerRecoleccion> {
  final _buscador = TextEditingController();
  String? _fincaId;
  String? _trabajadorId;
  String _busqueda = '';
  bool _eliminando = false;

  @override
  void didUpdateWidget(ContenidoVerRecoleccion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_fincaId != null &&
        !widget.fincas.any((finca) => finca.id == _fincaId)) {
      _fincaId = null;
      _trabajadorId = null;
    }
    if (_trabajadorId != null &&
        !widget.cosechas.any(
          (cosecha) =>
              (_fincaId == null || cosecha.fincaId == _fincaId) &&
              claveTrabajadorCosecha(cosecha) == _trabajadorId,
        )) {
      _trabajadorId = null;
    }
  }

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fincas =
        widget.fincas.where((finca) => finca.id != null).toList()..sort(
          (a, b) => normalizarBusqueda(
            a.nombre,
          ).compareTo(normalizarBusqueda(b.nombre)),
        );
    final pendientes = agruparRecoleccionPendiente(
      widget.cosechas.where(
        (cosecha) => _fincaId == null || cosecha.fincaId == _fincaId,
      ),
    );
    final visibles = pendientes.where(
      (trabajador) => normalizarBusqueda(
        nombreTrabajadorRecoleccion(trabajador.nombre),
      ).contains(_busqueda),
    );
    final filas =
        <({RecoleccionPendienteTrabajador trabajador, CosechaModel? registro})>[
          for (final trabajador in visibles) ...[
            (trabajador: trabajador, registro: null),
            if (trabajador.id == _trabajadorId)
              for (final registro in trabajador.registros)
                (trabajador: trabajador, registro: registro),
          ],
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.aviso case final aviso?) ...[
                aviso,
                const SizedBox(height: 10),
              ],
              if (fincas.isNotEmpty) ...[
                _selectorFinca(fincas),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _buscador,
                decoration: InputDecoration(
                  labelText: 'Buscar trabajador',
                  prefixIcon: const Icon(Icons.search, color: recoleccionVerde),
                  filled: true,
                  fillColor: Colors.white,
                  suffixIcon:
                      _busqueda.isEmpty
                          ? null
                          : IconButton(
                            tooltip: 'Borrar búsqueda',
                            onPressed:
                                () => setState(() {
                                  _buscador.clear();
                                  _busqueda = '';
                                }),
                            icon: const Icon(Icons.close),
                          ),
                ),
                onChanged:
                    (texto) =>
                        setState(() => _busqueda = normalizarBusqueda(texto)),
              ),
              const SizedBox(height: 14),
              const TituloRecoleccion(
                'Kilos pendientes por trabajador',
                Icons.scale_outlined,
              ),
            ],
          ),
        ),
        if (filas.isEmpty)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                PanelRecoleccion(
                  child: EstadoRecoleccion(
                    pendientes.isEmpty
                        ? 'No hay recolecciones pendientes para esta selección.'
                        : 'No encontramos trabajadores pendientes con ese nombre.',
                  ),
                ),
              ],
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: filas.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, indice) {
                final fila = filas[indice];
                final registro = fila.registro;
                if (registro == null) {
                  final abierto = _trabajadorId == fila.trabajador.id;
                  return Builder(
                    key: ValueKey(fila.trabajador.id),
                    builder:
                        (tarjeta) => TarjetaTrabajadorPendiente(
                          trabajador: fila.trabajador,
                          abierto: abierto,
                          alTocar:
                              () => _mostrarTrabajador(
                                tarjeta,
                                abierto ? null : fila.trabajador.id,
                              ),
                        ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(left: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (filas[indice - 1].registro == null)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 7),
                          child: Text(
                            'Historial pendiente',
                            style: TextStyle(
                              color: recoleccionSecundario,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      TarjetaCosechaPendiente(
                        registro: registro,
                        alTocar: () => _abrirDetalle(registro),
                        alEliminar:
                            registro.id == null || _eliminando
                                ? null
                                : () => _eliminar(registro),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _selectorFinca(List<FincaModel> fincas) => InputDecorator(
    decoration: const InputDecoration(
      labelText: 'Filtrar por finca',
      prefixIcon: Icon(Icons.landscape_outlined, color: recoleccionVerde),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _fincaId,
        hint: const Text('Todas las fincas'),
        isDense: true,
        isExpanded: true,
        onChanged:
            (valor) => setState(() {
              _fincaId = valor;
              _trabajadorId = null;
            }),
        items: [
          const DropdownMenuItem<String>(child: Text('Todas las fincas')),
          for (final finca in fincas)
            DropdownMenuItem(
              value: finca.id,
              child: Text(finca.nombre, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    ),
  );

  void _mostrarTrabajador(BuildContext tarjeta, String? id) {
    FocusScope.of(context).unfocus();
    setState(() => _trabajadorId = id);
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && tarjeta.mounted && _trabajadorId == id) {
          Scrollable.ensureVisible(
            tarjeta,
            duration: const Duration(milliseconds: 220),
            alignment: 0.07,
          );
        }
      });
    }
  }

  void _abrirDetalle(CosechaModel registro) {
    final fecha = fechaCosechaBogota(registro.fecha);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 720),
      backgroundColor: recoleccionFondo,
      builder:
          (context) => SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PanelRecoleccion(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      nombreTrabajadorRecoleccion(registro.trabajadorNombre),
                      style: Theme.of(
                        context,
                      ).textTheme.headlineSmall?.copyWith(
                        color: recoleccionTinta,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      kilosRecoleccion(pesoPendiente(registro)),
                      style: const TextStyle(
                        color: recoleccionVerde,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Finca · ${nombreFincaRecoleccion(registro.fincaNombre)}',
                    ),
                    Text(
                      'Lote · ${nombreLoteRecoleccion(registro.loteNombre)}',
                    ),
                    Text('Fecha · ${fechaRecoleccion(registro.fecha)}'),
                    if (fecha != null)
                      Text(
                        'Hora · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(fecha), alwaysUse24HourFormat: true)}',
                      ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  Future<void> _eliminar(CosechaModel registro) async {
    final id = registro.id;
    if (id == null || _eliminando) return;
    setState(() => _eliminando = true);
    try {
      final confirmar = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('¿Eliminar recolección?'),
              content: Text(
                'Se eliminará el registro de ${nombreTrabajadorRecoleccion(registro.trabajadorNombre)} '
                'del ${fechaRecoleccion(registro.fecha)} (${kilosRecoleccion(pesoPendiente(registro))}).',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: recoleccionRojo,
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Eliminar registro'),
                ),
              ],
            ),
      );
      if (confirmar != true || !mounted) return;
      await RecoleccionService.eliminarCosecha(id);
      if (mounted) _mensaje('Registro eliminado.');
    } catch (_) {
      if (mounted) {
        _mensaje('No se pudo eliminar el registro. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _eliminando = false);
    }
  }

  void _mensaje(String texto) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(texto)));
}
