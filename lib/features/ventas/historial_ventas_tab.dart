import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';
import '../../fincas/finca_model.dart';
import 'panel_resumen_ventas.dart';
import 'resumen_ventas.dart';
import 'ventas_model.dart';
import 'ventas_service.dart';
import 'ventas_widgets.dart';

class HistorialVentasTab extends StatefulWidget {
  const HistorialVentasTab({
    super.key,
    required this.fincas,
    required this.reintentarFincas,
  });

  final AsyncSnapshot<List<FincaModel>> fincas;
  final VoidCallback reintentarFincas;

  @override
  State<HistorialVentasTab> createState() => _HistorialVentasTabState();
}

class _HistorialVentasTabState extends State<HistorialVentasTab>
    with AutomaticKeepAliveClientMixin {
  late Stream<List<VentaModel>> _ventas = VentaService.obtenerVentas();

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<VentaModel>>(
      stream: _ventas,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: EstadoVentas(texto: 'Cargando ventas…', cargando: true),
            ),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: EstadoVentas(
                texto: 'No se pudo cargar el historial de ventas.',
                reintentar:
                    () =>
                        setState(() => _ventas = VentaService.obtenerVentas()),
              ),
            ),
          );
        }
        return ContenidoHistorialVentas(
          ventas: snapshot.data ?? [],
          fincas: widget.fincas.data ?? [],
          reintentarFincas:
              widget.fincas.hasError ? widget.reintentarFincas : null,
        );
      },
    );
  }
}

class ContenidoHistorialVentas extends StatefulWidget {
  const ContenidoHistorialVentas({
    super.key,
    required this.ventas,
    required this.fincas,
    this.reintentarFincas,
  });

  final List<VentaModel> ventas;
  final List<FincaModel> fincas;
  final VoidCallback? reintentarFincas;

  @override
  State<ContenidoHistorialVentas> createState() =>
      _ContenidoHistorialVentasState();
}

class _ContenidoHistorialVentasState extends State<ContenidoHistorialVentas> {
  final _buscador = TextEditingController();
  String _consulta = '';
  String? _fincaId;
  PeriodoVentas _periodo = PeriodoVentas.todo;
  bool _eliminando = false;

  @override
  void didUpdateWidget(ContenidoHistorialVentas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.fincas.any((finca) => finca.id == _fincaId)) _fincaId = null;
  }

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final filtradas =
        widget.ventas
            .where(
              (venta) =>
                  (_fincaId == null || venta.fincaId == _fincaId) &&
                  _periodo.incluye(venta.fecha, hoy),
            )
            .toList();
    final resumen = ResumenVentas.calcular(
      filtradas,
      periodo: _periodo,
      hoy: hoy,
    );
    final historial =
        filtradas
            .where(
              (venta) => normalizarNombreVenta(
                '${venta.comprador} ${venta.fincaNombre}',
              ).contains(_consulta),
            )
            .toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: historial.isEmpty ? 2 : historial.length + 1,
      itemBuilder: (context, indice) {
        if (indice == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _filtros(),
              const SizedBox(height: 12),
              PanelResumenVentas(resumen: resumen),
              const SizedBox(height: 18),
              const TituloVentas(
                'Historial de ventas',
                icono: Icons.history_rounded,
              ),
              const SizedBox(height: 10),
              if (filtradas.isNotEmpty) ...[
                TextField(
                  controller: _buscador,
                  onChanged:
                      (texto) => setState(
                        () => _consulta = normalizarNombreVenta(texto),
                      ),
                  decoration: InputDecoration(
                    labelText: 'Buscar comprador o finca en el historial',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon:
                        _consulta.isEmpty
                            ? null
                            : IconButton(
                              tooltip: 'Borrar búsqueda',
                              icon: const Icon(Icons.close),
                              onPressed:
                                  () => setState(() {
                                    _buscador.clear();
                                    _consulta = '';
                                  }),
                            ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        }
        if (historial.isEmpty) {
          return EstadoVentas(
            texto:
                widget.ventas.isEmpty
                    ? 'Aún no hay ventas registradas.'
                    : filtradas.isEmpty
                    ? 'No hay ventas para la finca y el período elegidos.'
                    : 'No encontramos ventas para esa búsqueda.',
          );
        }
        final venta = historial[indice - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _TarjetaVenta(
            venta: venta,
            onTap: () => _abrirDetalle(venta),
            onEliminar:
                venta.id == null || _eliminando
                    ? null
                    : () => _confirmarEliminar(venta),
          ),
        );
      },
    );
  }

  Widget _filtros() {
    final fincas =
        widget.fincas.where((finca) => finca.id != null).toList()..sort(
          (a, b) => normalizarNombreVenta(
            a.nombre,
          ).compareTo(normalizarNombreVenta(b.nombre)),
        );
    final selectorFinca = InputDecorator(
      decoration: const InputDecoration(labelText: 'Finca'),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _fincaId,
          isExpanded: true,
          isDense: true,
          hint: const Text('Todas las fincas'),
          onChanged: (id) => setState(() => _fincaId = id),
          items: [
            const DropdownMenuItem<String>(child: Text('Todas las fincas')),
            for (final finca in fincas)
              DropdownMenuItem(
                value: finca.id,
                child: Text(
                  fincaVenta(finca.nombre),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
    final selectorPeriodo = InputDecorator(
      decoration: const InputDecoration(labelText: 'Período'),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<PeriodoVentas>(
          value: _periodo,
          isExpanded: true,
          isDense: true,
          onChanged:
              (periodo) =>
                  setState(() => _periodo = periodo ?? PeriodoVentas.todo),
          items: [
            for (final periodo in PeriodoVentas.values)
              DropdownMenuItem(value: periodo, child: Text(periodo.etiqueta)),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.reintentarFincas != null) ...[
          EstadoVentas(
            texto: 'No se pudo cargar el filtro de fincas.',
            reintentar: widget.reintentarFincas,
          ),
          const SizedBox(height: 10),
        ],
        LayoutBuilder(
          builder: (context, espacio) {
            if (fincas.isEmpty) return selectorPeriodo;
            if (espacio.maxWidth < 355) {
              return Column(
                children: [
                  selectorFinca,
                  const SizedBox(height: 8),
                  selectorPeriodo,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: selectorFinca),
                const SizedBox(width: 10),
                Expanded(child: selectorPeriodo),
              ],
            );
          },
        ),
      ],
    );
  }

  void _abrirDetalle(VentaModel venta) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ventasFondo,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 700),
      builder:
          (context) => FractionallySizedBox(
            heightFactor: 0.84,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Text(
                  compradorVenta(venta.comprador),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: ventasTinta,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${fincaVenta(venta.fincaNombre)} · ${fechaVenta(venta.fecha)}',
                ),
                const SizedBox(height: 12),
                PanelVentas(
                  color: ventasHoja,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      const Text('Total de la venta'),
                      Text(
                        formatoCOP(venta.totalPagar),
                        style: const TextStyle(
                          color: ventasVerde,
                          fontWeight: FontWeight.w800,
                          fontSize: 22,
                        ),
                      ),
                      Text('${formatoNumero(venta.totalLatas)} latas'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const TituloVentas(
                  'Detalle por tipo de café',
                  icono: Icons.coffee_outlined,
                ),
                const SizedBox(height: 8),
                if (venta.items.isEmpty)
                  const EstadoVentas(
                    texto:
                        'Este registro conserva el total de la venta. No tiene desglose por tipo de café.',
                  ),
                for (final item in venta.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: PanelVentas(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                item.tipoCafe.isEmpty
                                    ? 'Sin tipo'
                                    : item.tipoCafe,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              EtiquetaEstadoCafeVenta(item.estadoCafe),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 10,
                            runSpacing: 4,
                            children: [
                              Text(
                                '${formatoNumero(item.latas)} latas · ${formatoCOP(item.precioPorLata)} por lata',
                              ),
                              Text(
                                formatoCOP(item.subtotal),
                                style: const TextStyle(
                                  color: ventasVerde,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
    );
  }

  Future<void> _confirmarEliminar(VentaModel venta) async {
    if (_eliminando || venta.id == null) return;
    setState(() => _eliminando = true);
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('¿Eliminar venta?'),
              content: Text(
                'Se eliminará la venta de ${formatoCOP(venta.totalPagar)} a ${compradorVenta(venta.comprador)}.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: ventasCereza),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Eliminar'),
                ),
              ],
            ),
      );
      if (confirmado != true || !mounted) return;
      await VentaService.eliminarVenta(venta.id!);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Venta eliminada.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo eliminar la venta. Inténtalo de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _eliminando = false);
    }
  }
}

class _TarjetaVenta extends StatelessWidget {
  const _TarjetaVenta({
    required this.venta,
    required this.onTap,
    this.onEliminar,
  });

  final VentaModel venta;
  final VoidCallback onTap;
  final VoidCallback? onEliminar;

  Set<EstadoCafeVenta> get _estados =>
      venta.items
          .map((item) => item.estadoCafe)
          .whereType<EstadoCafeVenta>()
          .toSet();

  @override
  Widget build(BuildContext context) => PanelVentas(
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: ventasHoja,
                  foregroundColor: ventasVerde,
                  child: Icon(Icons.receipt_long_outlined, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        compradorVenta(venta.comprador),
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          color: ventasTinta,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        fincaVenta(venta.fincaNombre),
                        style: const TextStyle(color: ventasTenue),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<bool>(
                  tooltip: 'Opciones de la venta',
                  enabled: onEliminar != null,
                  onSelected: (_) => onEliminar?.call(),
                  itemBuilder:
                      (_) => [
                        const PopupMenuItem(
                          value: true,
                          child: Text('Eliminar venta'),
                        ),
                      ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Text(
                    formatoCOP(venta.totalPagar),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: ventasVerde,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${formatoNumero(venta.totalLatas)} latas',
                    style: const TextStyle(color: ventasTenue),
                  ),
                  Text(
                    fechaVenta(venta.fecha),
                    style: const TextStyle(color: ventasTenue),
                  ),
                ],
              ),
            ),
            if (_estados.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final estado in _estados)
                    EtiquetaEstadoCafeVenta(estado),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
