import 'package:flutter/material.dart';

import '../../core/acciones_pdf.dart';
import '../../core/formatos_colombia.dart' show formatoNumero;
import '../../fincas/finca_model.dart';
import '../Calendario de actividades/tarea.dart' show hoyBogota;
import '../liquidacion/liquidacion.dart';
import '../liquidacion/liquidacion_widgets.dart';
import '../liquidacion/liquidaciones_service.dart';
import 'gasto_finca.dart';
import 'gastos_finca_service.dart';
import 'informe_gastos.dart';
import 'panel_gastos.dart';
import 'registrar_gasto_screen.dart';

class GastosFincaScreen extends StatefulWidget {
  const GastosFincaScreen({super.key, this.fincaInicialId});

  final String? fincaInicialId;

  @override
  State<GastosFincaScreen> createState() => _GastosFincaScreenState();
}

class _GastosFincaScreenState extends State<GastosFincaScreen> {
  late final _servicio = GastosFincaService.paraUsuarioActual();
  late final _servicioLiquidaciones = LiquidacionesService.paraUsuarioActual();
  late var _fincas = _servicioLiquidaciones?.fincas();
  late String? _fincaId = widget.fincaInicialId;
  late int _anio = hoyBogota().year;
  late int _mes = hoyBogota().month;
  bool _verAnio = false;
  CategoriaGasto? _categoria;
  int _visibles = 20;

  @override
  Widget build(BuildContext context) => MarcoLiquidacion(
    titulo: 'Gastos de finca',
    child: StreamBuilder<List<FincaModel>>(
      stream: _fincas,
      builder: (context, snapshot) {
        if (_servicio == null || _servicioLiquidaciones == null) {
          return const EstadoPanelLiquidacion(
            texto: 'Inicia sesión para administrar los gastos.',
          );
        }
        if (!snapshot.hasData || snapshot.hasError) {
          return _estado(
            snapshot,
            'cargar las fincas',
            () => setState(() => _fincas = _servicioLiquidaciones.fincas()),
          );
        }
        final fincas =
            snapshot.data!.where((finca) => finca.id != null).toList();
        if (fincas.isEmpty) {
          return const EstadoPanelLiquidacion(
            texto: 'Registra una finca para empezar a anotar sus gastos.',
          );
        }
        final finca =
            fincas.where((finca) => finca.id == _fincaId).firstOrNull ??
            fincas.first;
        return _GastosDeFinca(
          key: ValueKey(finca.id),
          finca: finca,
          servicio: _servicio,
          servicioLiquidaciones: _servicioLiquidaciones,
          cabecera: PanelLiquidacion(
            child: DropdownButtonFormField<String>(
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
                      nombreFincaLiquidacion(item.nombre),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged:
                  (id) => setState(() {
                    _fincaId = id;
                    _categoria = null;
                    _visibles = 20;
                  }),
            ),
          ),
          registrar: () => _registrar(finca),
          construirResumen:
              (gastos, omitidos) => _resumen(finca, gastos, omitidos),
        );
      },
    ),
  );

  Future<void> _registrar(FincaModel finca) async {
    final hoy = hoyBogota();
    final inicio = DateTime.utc(_anio, _mes);
    final fecha = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(
        builder:
            (_) => RegistrarGastoScreen(
              fincaId: finca.id!,
              finca: nombreFincaLiquidacion(finca.nombre),
              servicio: _servicio!,
              fechaInicial:
                  inicio.isAfter(hoy) ||
                          (_anio == hoy.year && _mes == hoy.month) ||
                          _anio < 1900
                      ? hoy
                      : inicio,
            ),
      ),
    );
    if (fecha == null || !mounted) return;
    setState(() {
      _anio = fecha.year;
      _mes = fecha.month;
      _verAnio = false;
      _categoria = null;
      _visibles = 20;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Gasto registrado.')));
  }

  List<Widget> _resumen(
    FincaModel finca,
    List<GastoFinca> gastos,
    int omitidos,
  ) {
    final anios =
        {
            hoyBogota().year,
            _anio,
            for (final gasto in gastos) gasto.fecha.year,
          }.toList()
          ..sort((a, b) => b.compareTo(a));
    final resumen = ResumenGastosFinca(gastos, anio: _anio, mes: _mes);
    final movimientos =
        (_verAnio ? resumen.gastosAnio : resumen.gastosMes)
            .where(
              (gasto) => _categoria == null || gasto.categoria == _categoria,
            )
            .toList();
    final periodo = _verAnio ? 'Año $_anio' : resumen.etiquetaMes;
    final nombre = nombreFincaLiquidacion(finca.nombre);
    final identificador = finca.id!.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '');
    return [
      PanelLiquidacion(
        child: Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                key: ValueKey('anio-$_anio'),
                value: _anio,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Año'),
                items: [
                  for (final anio in anios)
                    DropdownMenuItem(value: anio, child: Text('$anio')),
                ],
                onChanged:
                    (anio) => setState(() {
                      _anio = anio!;
                      _visibles = 20;
                    }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<int>(
                key: ValueKey('mes-$_mes'),
                value: _mes,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Mes'),
                items: [
                  for (final (i, mes) in mesesGastos.indexed)
                    DropdownMenuItem(
                      value: i + 1,
                      child: Text(mes, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (mes) => _seleccionarMes(mes!),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, espacio) {
          final cards = [
            TotalLiquidacion(
              etiqueta: 'Total mensual',
              valor: importeGasto(resumen.totalMes),
              detalle: resumen.etiquetaMes,
              icono: Icons.calendar_view_month_outlined,
            ),
            TotalLiquidacion(
              etiqueta: 'Total anual',
              valor: importeGasto(resumen.totalAnio),
              detalle: 'Enero a diciembre de $_anio',
              icono: Icons.calendar_today_outlined,
            ),
          ];
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tarjeta in cards)
                SizedBox(
                  width:
                      espacio.maxWidth >= 480
                          ? (espacio.maxWidth - 8) / 2
                          : espacio.maxWidth,
                  child: tarjeta,
                ),
            ],
          );
        },
      ),
      if (omitidos > 0) ...[
        const SizedBox(height: 8),
        EstadoPanelLiquidacion(
          icono: Icons.warning_amber_rounded,
          texto:
              '${formatoNumero(omitidos)} movimientos de esta finca tienen fecha o monto incompleto y quedaron fuera de los totales.',
        ),
      ],
      const SizedBox(height: 12),
      const Text(
        'Pagos a obreros incluye el monto neto de las liquidaciones de cosecha.',
        style: TextStyle(color: tenueLiquidacion),
      ),
      const SizedBox(height: 12),
      GraficaMensualGastos(resumen: resumen, alSeleccionar: _seleccionarMes),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Ver mes')),
            ButtonSegment(value: true, label: Text('Ver año')),
          ],
          selected: {_verAnio},
          onSelectionChanged:
              (seleccion) => setState(() {
                _verAnio = seleccion.single;
                _visibles = 20;
              }),
        ),
      ),
      const SizedBox(height: 10),
      CategoriasGastos(
        totales: _verAnio ? resumen.porCategoriaAnio : resumen.porCategoriaMes,
        seleccionada: _categoria,
        alSeleccionar:
            (categoria) => setState(() {
              _categoria = categoria;
              _visibles = 20;
            }),
      ),
      const SizedBox(height: 12),
      PanelLiquidacion(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Informe de gastos',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Resumen mensual y anual, con movimientos del ${_verAnio ? 'año' : 'mes'}.',
              style: const TextStyle(color: tenueLiquidacion),
            ),
            const SizedBox(height: 8),
            AccionesPdf(
              color: verdeLiquidacion,
              nombre:
                  'gastos-$identificador-$_anio${_verAnio ? '' : '-${_mes.toString().padLeft(2, '0')}'}',
              generar:
                  () => generarInformeGastos(
                    nombre,
                    resumen,
                    detalleAnual: _verAnio,
                    omitidos: omitidos,
                  ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Text(
        'Movimientos · $periodo',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: tintaLiquidacion,
        ),
      ),
      if (_categoria != null)
        Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            label: Text(_categoria!.etiqueta),
            onDeleted:
                () => setState(() {
                  _categoria = null;
                  _visibles = 20;
                }),
          ),
        ),
      const SizedBox(height: 8),
      if (movimientos.isEmpty)
        const EstadoPanelLiquidacion(
          texto: 'No hay movimientos para esta selección.',
        )
      else ...[
        for (final gasto in movimientos.take(_visibles))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PanelLiquidacion(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(
                  iconoGasto(gasto.categoria),
                  color: verdeLiquidacion,
                ),
                title: Text(
                  gasto.concepto.isEmpty
                      ? gasto.categoria.etiqueta
                      : gasto.concepto,
                ),
                subtitle: Text(
                  '${fechaGasto(gasto.fecha)} · ${gasto.categoria.etiqueta}',
                ),
                trailing: Text(
                  importeGasto(gasto.centavos),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: verdeLiquidacion,
                  ),
                ),
              ),
            ),
          ),
        if (movimientos.length > _visibles)
          OutlinedButton(
            onPressed: () => setState(() => _visibles += 20),
            child: const Text('Ver más movimientos'),
          ),
      ],
    ];
  }

  void _seleccionarMes(int mes) => setState(() {
    _mes = mes;
    _verAnio = false;
    _visibles = 20;
  });
}

class _GastosDeFinca extends StatefulWidget {
  const _GastosDeFinca({
    super.key,
    required this.finca,
    required this.servicio,
    required this.servicioLiquidaciones,
    required this.cabecera,
    required this.registrar,
    required this.construirResumen,
  });

  final FincaModel finca;
  final GastosFincaService servicio;
  final LiquidacionesService servicioLiquidaciones;
  final Widget cabecera;
  final VoidCallback registrar;
  final List<Widget> Function(List<GastoFinca>, int) construirResumen;

  @override
  State<_GastosDeFinca> createState() => _GastosDeFincaState();
}

class _GastosDeFincaState extends State<_GastosDeFinca> {
  late var _gastos = widget.servicio.observar(widget.finca.id!);
  late var _liquidaciones = widget.servicioLiquidaciones.historial(
    fincaId: widget.finca.id,
  );

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<({List<GastoFinca> gastos, int incompletos})>(
        stream: _gastos,
        builder:
            (context, manuales) => StreamBuilder<List<Liquidacion>>(
              stream: _liquidaciones,
              builder:
                  (context, liquidaciones) => ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    children: [
                      widget.cabecera,
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: widget.registrar,
                        icon: const Icon(Icons.add),
                        label: const Text('Registrar gasto'),
                        style: FilledButton.styleFrom(
                          backgroundColor: verdeLiquidacion,
                          minimumSize: const Size.fromHeight(46),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (!manuales.hasData || manuales.hasError)
                        _estado(
                          manuales,
                          'consultar los gastos',
                          () => setState(
                            () =>
                                _gastos = widget.servicio.observar(
                                  widget.finca.id!,
                                ),
                          ),
                        )
                      else if (!liquidaciones.hasData || liquidaciones.hasError)
                        _estado(
                          liquidaciones,
                          'consultar las liquidaciones',
                          () => setState(
                            () =>
                                _liquidaciones = widget.servicioLiquidaciones
                                    .historial(fincaId: widget.finca.id),
                          ),
                        )
                      else
                        ...widget.construirResumen(
                          [
                            ...manuales.data!.gastos,
                            ...liquidaciones.data!
                                .map(GastoFinca.desdeLiquidacion)
                                .whereType<GastoFinca>(),
                          ],
                          manuales.data!.incompletos +
                              liquidaciones.data!
                                  .where(
                                    (registro) =>
                                        registro.fecha == null ||
                                        registro.total == null ||
                                        (registro.total! > 0 &&
                                            !montoLiquidacionValido(
                                              registro.total!,
                                            )),
                                  )
                                  .length,
                        ),
                    ],
                  ),
            ),
      );
}

Widget _estado(
  AsyncSnapshot<Object?> estado,
  String accion,
  VoidCallback reintentar,
) =>
    estado.hasError
        ? EstadoPanelLiquidacion(
          texto: mensajeErrorLiquidacion(estado.error!, accion),
          reintentar: reintentar,
        )
        : const EstadoPanelLiquidacion(
          texto: 'Cargando gastos de la finca…',
          cargando: true,
        );
