import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';
import '../../fincas/finca_model.dart';
import '../Calendario de actividades/tarea.dart' show hoyBogota;
import '../gastos/gasto_finca.dart';
import '../gastos/gastos_finca_service.dart';
import '../liquidacion/liquidacion.dart';
import '../liquidacion/liquidacion_widgets.dart'
    show
        PanelLiquidacion,
        TotalLiquidacion,
        EstadoPanelLiquidacion,
        fondoLiquidacion,
        tintaLiquidacion,
        tenueLiquidacion,
        verdeLiquidacion,
        claroLiquidacion;
import '../liquidacion/liquidaciones_service.dart';
import '../recoleccion/cosecha_model.dart';
import '../recoleccion/recoleccion_service.dart';
import '../ventas/ventas_model.dart';
import '../ventas/ventas_service.dart';
import 'graficas_finca.dart';
import 'produccion_finca.dart';

class EstadisticasScreen extends StatefulWidget {
  const EstadisticasScreen({super.key, this.fincaInicialId});
  final String? fincaInicialId;

  @override
  State<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

class _EstadisticasScreenState extends State<EstadisticasScreen> {
  late final _liquidaciones = LiquidacionesService.paraUsuarioActual();
  late final _gastos = GastosFincaService.paraUsuarioActual();
  late var _fincas = _liquidaciones?.fincas();
  late String? _fincaId = widget.fincaInicialId;
  PeriodoFinca _periodo = PeriodoFinca.historico;
  int _revision = 0;

  @override
  void didUpdateWidget(covariant EstadisticasScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.fincaInicialId != oldWidget.fincaInicialId) {
      _fincaId = widget.fincaInicialId;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: fondoLiquidacion,
    appBar: AppBar(
      title: const Text('Estadísticas de finca'),
      backgroundColor: fondoLiquidacion,
      foregroundColor: tintaLiquidacion,
    ),
    body: SafeArea(
      child: StreamBuilder<List<FincaModel>>(
        stream: _fincas,
        builder: (context, estado) {
          final liquidaciones = _liquidaciones;
          final gastos = _gastos;
          if (liquidaciones == null || gastos == null) {
            return _mensaje(
              const EstadoPanelLiquidacion(
                texto: 'Inicia sesión para ver las estadísticas.',
              ),
            );
          }
          if (estado.hasError) {
            return _mensaje(
              EstadoPanelLiquidacion(
                texto: 'No se pudieron cargar las fincas.',
                reintentar:
                    () => setState(() => _fincas = liquidaciones.fincas()),
              ),
            );
          }
          if (!estado.hasData) {
            return _mensaje(
              const EstadoPanelLiquidacion(
                texto: 'Cargando fincas…',
                cargando: true,
              ),
            );
          }
          final fincas =
              estado.data!.where((finca) => finca.id != null).toList();
          if (fincas.isEmpty) {
            return _mensaje(
              const EstadoPanelLiquidacion(
                texto: 'Registra una finca para ver su producción.',
              ),
            );
          }
          final finca =
              fincas.where((finca) => finca.id == _fincaId).firstOrNull ??
              fincas.first;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  PanelLiquidacion(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey(finca.id),
                          value: finca.id,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Finca',
                            prefixIcon: Icon(Icons.landscape_outlined),
                          ),
                          items: [
                            for (final item in fincas)
                              DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  item.nombre,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged:
                              (valor) => setState(() => _fincaId = valor),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final periodo in PeriodoFinca.values)
                              ChoiceChip(
                                label: Text(periodo.etiqueta),
                                selected: _periodo == periodo,
                                onSelected:
                                    (_) => setState(() => _periodo = periodo),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DatosFinca(
                    key: ValueKey((finca.id, _revision)),
                    fincaId: finca.id!,
                    servicioLiquidaciones: liquidaciones,
                    servicioGastos: gastos,
                    reintentar: () => setState(() => _revision++),
                    construir:
                        (datos) => PanelProduccionFinca(
                          resumen: ResumenProduccionFinca(
                            datos,
                            _periodo,
                            hoyBogota(),
                          ),
                        ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

Widget _mensaje(Widget contenido) =>
    Padding(padding: const EdgeInsets.all(16), child: contenido);

class _DatosFinca extends StatefulWidget {
  const _DatosFinca({
    super.key,
    required this.fincaId,
    required this.servicioLiquidaciones,
    required this.servicioGastos,
    required this.reintentar,
    required this.construir,
  });

  final String fincaId;
  final LiquidacionesService servicioLiquidaciones;
  final GastosFincaService servicioGastos;
  final VoidCallback reintentar;
  final Widget Function(DatosProduccionFinca) construir;

  @override
  State<_DatosFinca> createState() => _DatosFincaState();
}

class _DatosFincaState extends State<_DatosFinca> {
  final _suscripciones = <StreamSubscription<dynamic>>[];
  List<CosechaModel>? _cosechas;
  List<Liquidacion>? _liquidaciones;
  List<VentaModel>? _ventas;
  ({List<GastoFinca> gastos, int incompletos})? _gastos;
  DatosProduccionFinca? _datos;
  Timer? _agruparCambios;
  String? _fuenteConError;

  @override
  void initState() {
    super.initState();
    final id = widget.fincaId;
    _observar(
      RecoleccionService.obtenerCosechasPorFinca(id),
      'las recolecciones',
      (datos) => _cosechas = datos,
    );
    _observar(
      widget.servicioLiquidaciones.historial(fincaId: id),
      'las liquidaciones',
      (datos) => _liquidaciones = datos,
    );
    _observar(
      VentaService.obtenerVentasPorFinca(id),
      'las ventas',
      (datos) => _ventas = datos,
    );
    _observar(
      widget.servicioGastos.observar(id),
      'los gastos',
      (datos) => _gastos = datos,
    );
  }

  void _observar<T>(Stream<T> stream, String nombre, ValueChanged<T> recibir) {
    _suscripciones.add(
      stream.listen(
        (datos) {
          recibir(datos);
          // La liquidación mueve los registros entre dos colecciones.
          _agruparCambios?.cancel();
          _agruparCambios = Timer(
            const Duration(milliseconds: 120),
            _actualizar,
          );
        },
        onError: (Object error) {
          if (mounted) setState(() => _fuenteConError = nombre);
        },
      ),
    );
  }

  void _actualizar() {
    final cosechas = _cosechas;
    final liquidaciones = _liquidaciones;
    final ventas = _ventas;
    final gastos = _gastos;
    if (!mounted ||
        cosechas == null ||
        liquidaciones == null ||
        ventas == null ||
        gastos == null) {
      return;
    }
    setState(
      () =>
          _datos = DatosProduccionFinca(
            pendientes: cosechas,
            liquidaciones: liquidaciones,
            ventas: ventas,
            gastos: gastos.gastos,
            gastosInvalidos: gastos.incompletos,
          ),
    );
  }

  @override
  void dispose() {
    _agruparCambios?.cancel();
    for (final suscripcion in _suscripciones) {
      suscripcion.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final datos = _datos;
    if (_fuenteConError case final nombre?) {
      return EstadoPanelLiquidacion(
        texto: 'No se pudieron cargar $nombre.',
        reintentar: widget.reintentar,
      );
    }
    if (datos == null) {
      return const EstadoPanelLiquidacion(
        texto: 'Cargando la actividad de la finca…',
        cargando: true,
      );
    }
    return widget.construir(datos);
  }
}

class PanelProduccionFinca extends StatelessWidget {
  const PanelProduccionFinca({super.key, required this.resumen});
  final ResumenProduccionFinca resumen;

  @override
  Widget build(BuildContext context) {
    final saldo = resumen.resultado;
    final margen = resumen.margen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultadoFinca(saldo: saldo, margen: margen),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, espacio) {
            final ancho =
                espacio.maxWidth >= 640
                    ? (espacio.maxWidth - 16) / 3
                    : (espacio.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: ancho,
                  child: _valor(
                    'Café recolectado',
                    '${formatoNumero(resumen.kilos)} kg',
                    Icons.scale_outlined,
                  ),
                ),
                SizedBox(
                  width: ancho,
                  child: _valor(
                    'Ingresos por ventas',
                    formatoCOP(resumen.ingresos / 100),
                    Icons.payments_outlined,
                  ),
                ),
                SizedBox(
                  width: ancho,
                  child: _valor(
                    'Costos registrados',
                    formatoCOP(resumen.costos / 100),
                    Icons.receipt_long_outlined,
                  ),
                ),
                SizedBox(
                  width: ancho,
                  child: _valor(
                    'Café vendido',
                    '${formatoNumero(resumen.latas)} latas',
                    Icons.shopping_basket_outlined,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        EvolucionFinca(resumen: resumen),
        if (resumen.kilosSinFecha > 0 || resumen.incompletos > 0) ...[
          const SizedBox(height: 8),
          EstadoPanelLiquidacion(
            texto: [
              if (resumen.kilosSinFecha > 0)
                '${formatoNumero(resumen.kilosSinFecha)} kg sin fecha se incluyen en el total histórico y quedan fuera de la gráfica temporal.',
              if (resumen.incompletos > 0)
                '${formatoNumero(resumen.incompletos)} movimientos tienen datos incompletos y quedaron fuera de los cálculos.',
            ].join(' '),
          ),
        ],
        const SizedBox(height: 12),
        MapaCostosFinca(costos: resumen.porCategoria),
        const SizedBox(height: 12),
        _VentasPorTipo(resumen: resumen),
        const SizedBox(height: 12),
        _RankingFinca(resumen: resumen),
      ],
    );
  }

  Widget _valor(String etiqueta, String valor, IconData icono) =>
      PanelLiquidacion(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, size: 19, color: verdeLiquidacion),
            const SizedBox(height: 5),
            Text(
              etiqueta,
              style: const TextStyle(color: tenueLiquidacion, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              valor,
              style: const TextStyle(
                color: tintaLiquidacion,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
}

class _ResultadoFinca extends StatelessWidget {
  const _ResultadoFinca({required this.saldo, required this.margen});
  final int saldo;
  final double? margen;

  @override
  Widget build(BuildContext context) => TotalLiquidacion(
    etiqueta: 'Resultado del periodo',
    valor: formatoCOP(saldo / 100),
    icono: saldo < 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded,
    detalle:
        margen == null
            ? 'Ingresos menos costos registrados'
            : 'Ingresos menos costos registrados · Margen ${formatoNumero(margen!, decimales: 1)} %',
  );
}

class _VentasPorTipo extends StatelessWidget {
  const _VentasPorTipo({required this.resumen});
  final ResumenProduccionFinca resumen;

  @override
  Widget build(BuildContext context) {
    final tipos =
        resumen.porTipoVenta.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Ventas de café',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: tintaLiquidacion,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (resumen.ventas == 0)
            const Text('Aún no hay ventas en este periodo.')
          else ...[
            Text(
              '${formatoNumero(resumen.ventas)} ventas'
              '${resumen.latas > 0 ? ' · Promedio por lata ${formatoCOP(resumen.ingresos / 100 / resumen.latas)}' : ''}',
              style: const TextStyle(color: tenueLiquidacion),
            ),
            for (final tipo in tipos)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Row(
                  children: [
                    Expanded(child: Text(tipo.key)),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        formatoCOP(tipo.value / 100),
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: verdeLiquidacion,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _RankingFinca extends StatefulWidget {
  const _RankingFinca({required this.resumen});
  final ResumenProduccionFinca resumen;

  @override
  State<_RankingFinca> createState() => _RankingFincaState();
}

class _RankingFincaState extends State<_RankingFinca> {
  bool _trabajadores = false;
  bool _ampliado = false;

  @override
  Widget build(BuildContext context) {
    final filas =
        _trabajadores ? widget.resumen.porTrabajador : widget.resumen.porLote;
    final mayor = filas.firstOrNull?.kilos ?? 1;
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Aportes a la producción',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: tintaLiquidacion,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Por lote'),
                selected: !_trabajadores,
                onSelected:
                    (_) => setState(() {
                      _trabajadores = false;
                      _ampliado = false;
                    }),
              ),
              ChoiceChip(
                label: const Text('Por trabajador'),
                selected: _trabajadores,
                onSelected:
                    (_) => setState(() {
                      _trabajadores = true;
                      _ampliado = false;
                    }),
              ),
            ],
          ),
          if (filas.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Aún no hay producción para esta selección.'),
            ),
          for (final fila in (_ampliado ? filas : filas.take(5)))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fila.nombre,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${formatoNumero(fila.kilos)} kg',
                        style: const TextStyle(
                          color: verdeLiquidacion,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: fila.kilos / mayor,
                    color: verdeLiquidacion,
                    backgroundColor: claroLiquidacion,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          if (filas.length > 5)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _ampliado = !_ampliado),
                child: Text(_ampliado ? 'Ver menos' : 'Ver todo el desglose'),
              ),
            ),
        ],
      ),
    );
  }
}
