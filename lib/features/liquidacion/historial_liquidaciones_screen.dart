import 'package:flutter/material.dart';

import '../../fincas/finca_model.dart';
import 'comprobante_acciones.dart';
import 'liquidacion.dart';
import 'liquidacion_widgets.dart';
import 'liquidaciones_service.dart';
import 'resumen_historial_liquidaciones.dart';
import 'semanas_liquidacion.dart';

class HistorialLiquidacionesScreen extends StatefulWidget {
  const HistorialLiquidacionesScreen({
    super.key,
    this.trabajadorId,
    this.fincaId,
    this.integrada = false,
  });

  final String? trabajadorId;
  final String? fincaId;
  final bool integrada;

  @override
  State<HistorialLiquidacionesScreen> createState() =>
      _HistorialLiquidacionesScreenState();
}

class _HistorialLiquidacionesScreenState
    extends State<HistorialLiquidacionesScreen> {
  late final _servicio = LiquidacionesService.paraUsuarioActual();
  late Stream<List<Liquidacion>>? _historial = _servicio?.historial();
  late Stream<List<FincaModel>>? _fincas =
      widget.fincaId == null ? _servicio?.fincas() : null;

  @override
  Widget build(BuildContext context) {
    final contenido = StreamBuilder<List<Liquidacion>>(
      stream: _historial,
      builder: (context, snapshot) {
        if (_servicio == null) {
          return const EstadoPanelLiquidacion(
            texto: 'Inicia sesión para ver las liquidaciones.',
          );
        }
        if (snapshot.hasError &&
            snapshot.connectionState != ConnectionState.waiting) {
          return EstadoPanelLiquidacion(
            texto: mensajeErrorLiquidacion(
              snapshot.error!,
              'cargar el historial',
            ),
            reintentar:
                () => setState(() => _historial = _servicio.historial()),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting ||
            !snapshot.hasData) {
          return const EstadoPanelLiquidacion(
            texto: 'Cargando liquidaciones…',
            cargando: true,
          );
        }

        final historial =
            snapshot.data!
                .where(
                  (registro) =>
                      (widget.trabajadorId == null ||
                          registro.trabajadorId == widget.trabajadorId) &&
                      (widget.fincaId == null ||
                          registro.fincaId == widget.fincaId),
                )
                .toList();
        return StreamBuilder<List<FincaModel>>(
          stream: _fincas,
          builder: (context, fincas) {
            final cargando = fincas.connectionState == ConnectionState.waiting;
            return ContenidoHistorialLiquidaciones(
              historial: historial,
              fincas: !cargando && !fincas.hasError ? fincas.data ?? [] : [],
              mensajeVacio:
                  widget.trabajadorId == null
                      ? 'Aún no hay liquidaciones. Las que confirmes en «Liquidar trabajador» aparecerán aquí.'
                      : 'Este trabajador todavía no tiene liquidaciones en esta finca.',
              estadoFincas:
                  cargando
                      ? const EstadoPanelLiquidacion(
                        texto: 'Cargando fincas…',
                        cargando: true,
                      )
                      : fincas.hasError
                      ? EstadoPanelLiquidacion(
                        texto: mensajeErrorLiquidacion(
                          fincas.error!,
                          'cargar las fincas',
                        ),
                        reintentar:
                            () => setState(() => _fincas = _servicio.fincas()),
                      )
                      : null,
            );
          },
        );
      },
    );
    return widget.integrada
        ? contenido
        : MarcoLiquidacion(titulo: 'Liquidaciones', child: contenido);
  }
}

class ContenidoHistorialLiquidaciones extends StatefulWidget {
  const ContenidoHistorialLiquidaciones({
    super.key,
    required this.historial,
    required this.fincas,
    required this.mensajeVacio,
    this.estadoFincas,
  });

  final List<Liquidacion> historial;
  final List<FincaModel> fincas;
  final String mensajeVacio;
  final Widget? estadoFincas;

  @override
  State<ContenidoHistorialLiquidaciones> createState() =>
      _ContenidoHistorialLiquidacionesState();
}

class _ContenidoHistorialLiquidacionesState
    extends State<ContenidoHistorialLiquidaciones> {
  final _buscador = TextEditingController();
  String _consulta = '';
  String? _fincaId;

  @override
  void didUpdateWidget(ContenidoHistorialLiquidaciones oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.estadoFincas == null &&
        !widget.fincas.any((finca) => finca.id == _fincaId)) {
      _fincaId = null;
    }
  }

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fincas = {
      for (final finca in widget.fincas)
        if (finca.id != null) finca.id!: nombreFincaLiquidacion(finca.nombre),
    };
    final finca = fincas.containsKey(_fincaId) ? _fincaId : null;
    final resultados =
        widget.historial
            .where(
              (registro) =>
                  (finca == null || registro.fincaId == finca) &&
                  normalizarBusqueda(
                    '${registro.trabajador} ${registro.finca}',
                  ).contains(_consulta),
            )
            .toList();
    final resumen = ResumenHistorial.calcular(
      resultados,
      ahora: DateTime.now(),
    );
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: resultados.isEmpty ? 2 : resultados.length + 1,
      itemBuilder: (context, indice) {
        if (indice == 0) {
          return _cabecera(fincas: fincas, finca: finca, resumen: resumen);
        }
        if (resultados.isEmpty) {
          return EstadoPanelLiquidacion(
            icono: Icons.receipt_long_outlined,
            texto:
                widget.historial.isNotEmpty
                    ? 'No hay liquidaciones con los filtros elegidos.'
                    : widget.mensajeVacio,
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _TarjetaHistorial(resultados[indice - 1]),
        );
      },
    );
  }

  Widget _cabecera({
    required Map<String, String> fincas,
    required String? finca,
    required ResumenHistorial resumen,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.estadoFincas != null) ...[
        widget.estadoFincas!,
        const SizedBox(height: 10),
      ],
      if (fincas.isNotEmpty) ...[
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Filtrar por finca',
            prefixIcon: Icon(Icons.landscape_outlined, color: verdeLiquidacion),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: finca,
              isDense: true,
              isExpanded: true,
              hint: const Text('Todas las fincas'),
              items: [
                const DropdownMenuItem<String>(child: Text('Todas las fincas')),
                for (final opcion in fincas.entries)
                  DropdownMenuItem(
                    value: opcion.key,
                    child: Text(opcion.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setState(() => _fincaId = value),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      if (widget.historial.isNotEmpty) ...[
        TextField(
          controller: _buscador,
          onChanged:
              (texto) => setState(() => _consulta = normalizarBusqueda(texto)),
          decoration: InputDecoration(
            labelText: 'Buscar por trabajador o finca',
            prefixIcon: const Icon(Icons.search),
            suffixIcon:
                _consulta.isEmpty
                    ? null
                    : IconButton(
                      tooltip: 'Borrar búsqueda',
                      onPressed:
                          () => setState(() {
                            _buscador.clear();
                            _consulta = '';
                          }),
                      icon: const Icon(Icons.close),
                    ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      ResumenHistorialLiquidaciones(resumen: resumen),
      const SizedBox(height: 16),
      Text(
        'Historial',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: tintaLiquidacion,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
    ],
  );
}

class _TarjetaHistorial extends StatelessWidget {
  const _TarjetaHistorial(this.registro);

  final Liquidacion registro;

  @override
  Widget build(BuildContext context) => PanelLiquidacion(
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap:
          () => Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => DetalleLiquidacionScreen(registro: registro),
            ),
          ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: claroLiquidacion,
                  foregroundColor: verdeLiquidacion,
                  child: Icon(Icons.receipt_long_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombreTrabajador(registro.trabajador),
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          color: tintaLiquidacion,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(nombreFincaLiquidacion(registro.finca)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: verdeLiquidacion),
              ],
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: claroLiquidacion,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    const Text('Total liquidado'),
                    Text(
                      formatoCOP(registro.total),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: verdeLiquidacion,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _dato(Icons.event_outlined, fechaLiquidacion(registro.fecha)),
                _dato(Icons.scale_outlined, formatoKilos(registro.kilos)),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dato(IconData icono, String texto) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icono, size: 16, color: verdeLiquidacion),
      const SizedBox(width: 5),
      Text(texto, style: const TextStyle(color: tenueLiquidacion)),
    ],
  );
}

class DetalleLiquidacionScreen extends StatelessWidget {
  const DetalleLiquidacionScreen({super.key, required this.registro});

  final Liquidacion registro;

  @override
  Widget build(BuildContext context) {
    final semanas = agruparSemanasLiquidacion(registro.recolecciones);
    return MarcoLiquidacion(
      titulo: 'Detalle de liquidación',
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        itemCount: semanas.isEmpty ? 2 : semanas.length + 1,
        itemBuilder: (context, indice) {
          if (indice == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TotalLiquidacion(
                  etiqueta: 'Total neto a pagar',
                  valor: formatoCOP(registro.total),
                  icono: Icons.payments_outlined,
                ),
                const SizedBox(height: 12),
                AccionesComprobante(registro: registro),
                if (registro.bruto != null) ...[
                  const SizedBox(height: 12),
                  PanelLiquidacion(
                    child: DesglosePagoLiquidacion(
                      bruto: registro.totalBruto,
                      descontado: registro.descontado,
                      saldo: registro.saldoDeuda,
                      descuentos: registro.descuentos,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                PanelLiquidacion(child: DatosLiquidacion(registro)),
                const SizedBox(height: 16),
                Text(
                  'Recolecciones liquidadas',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
              ],
            );
          }
          if (semanas.isEmpty) {
            return const EstadoPanelLiquidacion(
              texto:
                  'Este registro conserva el resumen de la liquidación. El desglose por recolección no está disponible.',
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TablaSemanaLiquidacion(semanas[indice - 1]),
          );
        },
      ),
    );
  }
}
