import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/formateador_numero_colombia.dart';
import '../../core/formatos_colombia.dart' show formatoNumero;

import '../../fincas/finca_model.dart';
import '../recoleccion/trabajador_model.dart';
import '../sincronizacion/estado_operaciones.dart';
import '../sincronizacion/operaciones_finca.dart';
import 'deudas_trabajador.dart';
import 'historial_liquidaciones_screen.dart';
import 'historial_pendiente_widget.dart';
import 'liquidacion.dart';
import 'liquidacion_widgets.dart';
import 'liquidaciones_service.dart';
import 'semanas_liquidacion.dart';

class LiquidacionScreen extends StatefulWidget {
  const LiquidacionScreen({
    super.key,
    this.integrada = false,
    this.fincaInicialId,
    this.operaciones,
  });

  final bool integrada;
  final String? fincaInicialId;
  final OperacionesFinca? operaciones;

  @override
  State<LiquidacionScreen> createState() => _LiquidacionScreenState();
}

class _LiquidacionScreenState extends State<LiquidacionScreen> {
  late final _servicio = LiquidacionesService.paraUsuarioActual();
  late Stream<List<FincaModel>>? _fincas = _servicio?.fincas();
  late Stream<List<TrabajadorModel>>? _trabajadores =
      _fincaId == null ? null : _servicio?.trabajadores(_fincaId!);
  late Stream<Map<String, List<RecoleccionLiquidacion>>>? _cosechas =
      _fincaId == null ? null : _servicio?.cosechasPendientes(_fincaId!);
  Stream<CuentaDeudas>? _deudas;
  final _precio = TextEditingController();
  final _formulario = GlobalKey<FormState>();
  late String? _fincaId = widget.fincaInicialId;
  String? _trabajadorId;
  bool _ocupado = false;

  @override
  void dispose() {
    _precio.dispose();
    super.dispose();
  }

  void _seleccionarFinca(String? id) {
    setState(() {
      _fincaId = id;
      _trabajadorId = null;
      _precio.clear();
      _trabajadores = id == null ? null : _servicio!.trabajadores(id);
      _cosechas = id == null ? null : _servicio!.cosechasPendientes(id);
      _deudas = null;
    });
  }

  void _seleccionarTrabajador(String? id) {
    FocusScope.of(context).unfocus();
    setState(() {
      _trabajadorId = id;
      _precio.clear();
      _deudas = id == null ? null : _servicio!.deudas(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final listado = StreamBuilder<List<FincaModel>>(
      stream: _fincas,
      builder: (context, snapshot) {
        if (_servicio == null) {
          return const EstadoPanelLiquidacion(
            texto: 'Inicia sesión para liquidar trabajadores.',
          );
        }
        if (snapshot.hasError &&
            snapshot.connectionState != ConnectionState.waiting) {
          return EstadoPanelLiquidacion(
            texto: mensajeErrorLiquidacion(
              snapshot.error!,
              'cargar las fincas',
            ),
            reintentar: () => setState(() => _fincas = _servicio.fincas()),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting ||
            !snapshot.hasData) {
          return const EstadoPanelLiquidacion(
            texto: 'Cargando fincas…',
            cargando: true,
          );
        }
        final fincas = snapshot.data!;
        if (fincas.isEmpty) {
          return const EstadoPanelLiquidacion(
            icono: Icons.landscape_outlined,
            texto: 'Registra una finca para empezar a liquidar trabajadores.',
          );
        }

        final finca = fincas.where((finca) => finca.id == _fincaId).firstOrNull;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            PanelLiquidacion(
              child: DropdownButtonHideUnderline(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Finca',
                    prefixIcon: Icon(Icons.landscape_outlined),
                  ),
                  child: DropdownButton<String>(
                    isExpanded: true,
                    isDense: true,
                    value: finca?.id,
                    hint: const Text('Selecciona una finca'),
                    onChanged: _ocupado ? null : _seleccionarFinca,
                    items: [
                      for (final finca in fincas)
                        DropdownMenuItem(
                          value: finca.id,
                          child: Text(
                            nombreFincaLiquidacion(finca.nombre),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_fincaId != null && finca == null) ...[
              const SizedBox(height: 12),
              const EstadoPanelLiquidacion(
                texto:
                    'La finca seleccionada ya no está disponible. Elige otra finca.',
              ),
            ],
            if (finca != null) ...[
              const SizedBox(height: 12),
              _historialPendiente(finca),
            ],
          ],
        );
      },
    );
    final operaciones = widget.operaciones;
    final contenido =
        operaciones == null
            ? listado
            : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: EstadoOperaciones(
                    operaciones: operaciones,
                    tipo: TipoOperacionFinca.liquidacion,
                  ),
                ),
                Expanded(child: listado),
              ],
            );
    return widget.integrada
        ? contenido
        : MarcoLiquidacion(titulo: 'Liquidar trabajador', child: contenido);
  }

  Widget _historialPendiente(
    FincaModel finca,
  ) => StreamBuilder<List<TrabajadorModel>>(
    key: ValueKey(finca.id),
    stream: _trabajadores,
    builder: (context, trabajadores) {
      if (trabajadores.hasError) {
        return EstadoPanelLiquidacion(
          texto: mensajeErrorLiquidacion(
            trabajadores.error!,
            'cargar los trabajadores',
          ),
          reintentar:
              () => setState(
                () => _trabajadores = _servicio!.trabajadores(finca.id!),
              ),
        );
      }
      if (!trabajadores.hasData ||
          trabajadores.connectionState == ConnectionState.waiting) {
        return const EstadoPanelLiquidacion(
          texto: 'Cargando trabajadores…',
          cargando: true,
        );
      }
      return StreamBuilder<Map<String, List<RecoleccionLiquidacion>>>(
        stream: _cosechas,
        builder: (context, cosechas) {
          if (cosechas.hasError) {
            return EstadoPanelLiquidacion(
              texto: mensajeErrorLiquidacion(
                cosechas.error!,
                'cargar las recolecciones pendientes',
              ),
              reintentar:
                  () => setState(
                    () => _cosechas = _servicio!.cosechasPendientes(finca.id!),
                  ),
            );
          }
          if (!cosechas.hasData ||
              cosechas.connectionState == ConnectionState.waiting) {
            return const EstadoPanelLiquidacion(
              texto: 'Buscando kilos pendientes…',
              cargando: true,
            );
          }
          final operaciones = widget.operaciones;
          return ListenableBuilder(
            listenable: Listenable.merge([
              operaciones?.cola,
              operaciones?.cosechas,
            ]),
            builder:
                (context, _) => _listaTrabajadores(
                  finca,
                  trabajadores.data!,
                  cosechas.data!,
                ),
          );
        },
      );
    },
  );

  Widget _listaTrabajadores(
    FincaModel finca,
    List<TrabajadorModel> trabajadores,
    Map<String, List<RecoleccionLiquidacion>> remotas,
  ) {
    final operaciones = widget.operaciones;
    final registros = {
      for (final entrada in remotas.entries)
        entrada.key: {for (final cosecha in entrada.value) cosecha.id: cosecha},
    };
    final cola = operaciones?.cosechas;
    if (cola != null) {
      for (final cosecha in cola.pendientes) {
        final id = cosecha.id!;
        if (cosecha.fincaId != finca.id || cola.rechazo(id) != null) continue;
        (registros[cosecha.trabajadorId] ??= {}).putIfAbsent(
          id,
          () => RecoleccionLiquidacion(
            id: id,
            lote: cosecha.loteNombre,
            fecha: cosecha.fecha,
            kilos: cosecha.kilos,
          ),
        );
      }
    }
    final pendientes = resumirKilosPendientes(trabajadores, {
      for (final entrada in registros.entries)
        entrada.key: entrada.value.values.toList()..sort(ordenarRecolecciones),
    });
    final elegido =
        pendientes
            .where((fila) => fila.trabajador.id == _trabajadorId)
            .firstOrNull;
    if (elegido != null) {
      final reservada =
          operaciones?.cola.pendientes.whereType<LiquidacionPendiente>().any(
            (registro) => registro.liquidacion.trabajadorId == _trabajadorId,
          ) ??
          false;
      if (reservada) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton(
              onPressed: () => _seleccionarTrabajador(null),
              child: const Text('Volver al historial por trabajador'),
            ),
            const EstadoPanelLiquidacion(
              texto:
                  'Este trabajador ya tiene una liquidación pendiente. Puedes consultar su estado arriba.',
            ),
          ],
        );
      }
      return _seccionRecolecciones(finca, elegido);
    }
    final hayRegistrosInvalidos = remotas.values.any(
      (filas) => filas.any((registro) => !registro.liquidable),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HistorialPendienteTrabajadores(
          trabajadores: pendientes,
          alSeleccionar:
              _ocupado
                  ? null
                  : (fila) => _seleccionarTrabajador(fila.trabajador.id),
        ),
        if (hayRegistrosInvalidos) ...[
          const SizedBox(height: 10),
          const EstadoPanelLiquidacion(
            icono: Icons.warning_amber_rounded,
            texto:
                'Algunas recolecciones pendientes tienen un peso inválido. Revísalas en Recolección.',
          ),
        ],
      ],
    );
  }

  Widget _seccionRecolecciones(
    FincaModel finca,
    KilosPendientesTrabajador elegido,
  ) {
    final trabajador = elegido.trabajador;
    final validas =
        elegido.registros.where((cosecha) => cosecha.liquidable).toList();
    final excedentes = math.max(
      0,
      validas.length - LiquidacionesService.maxRecolecciones,
    );
    final seleccion = validas.sublist(excedentes);
    final kilosPago = seleccion.fold(
      0.0,
      (suma, cosecha) => suma + cosecha.kilos!,
    );
    final semanas = agruparSemanasLiquidacion(validas);
    return Column(
      key: ValueKey(trabajador.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _ocupado ? null : () => _seleccionarTrabajador(null),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Volver al historial por trabajador'),
          ),
        ),
        TotalLiquidacion(
          etiqueta: nombreTrabajador(trabajador.nombre),
          valor: formatoKilos(elegido.kilos),
          detalle: '${formatoNumero(validas.length)} recolecciones pendientes',
          icono: Icons.scale_outlined,
        ),
        const SizedBox(height: 16),
        Text(
          'Recolecciones pendientes',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: tintaLiquidacion,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 395),
          child: ListView.separated(
            primary: false,
            shrinkWrap: true,
            itemCount: semanas.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, indice) => TablaSemanaLiquidacion(semanas[indice]),
          ),
        ),
        if (elegido.registros.length > validas.length) ...[
          const SizedBox(height: 10),
          EstadoPanelLiquidacion(
            icono: Icons.warning_amber_rounded,
            texto:
                '${formatoNumero(elegido.registros.length - validas.length)} registros tienen un peso inválido. Revísalos en Recolección.',
          ),
        ],
        if (excedentes > 0) ...[
          const SizedBox(height: 10),
          EstadoPanelLiquidacion(
            texto:
                'Este pago incluye ${formatoNumero(seleccion.length)} registros por ${formatoKilos(kilosPago)}. Los otros ${formatoNumero(excedentes)} siguen pendientes.',
          ),
        ],
        const SizedBox(height: 12),
        StreamBuilder<CuentaDeudas>(
          stream: _deudas,
          builder: (context, estado) {
            if (estado.hasError) {
              return EstadoPanelLiquidacion(
                texto: mensajeErrorLiquidacion(
                  estado.error!,
                  'consultar las deudas',
                ),
                reintentar:
                    () => setState(
                      () => _deudas = _servicio!.deudas(trabajador.id!),
                    ),
              );
            }
            if (!estado.hasData) {
              return const EstadoPanelLiquidacion(
                texto: 'Consultando deudas…',
                cargando: true,
              );
            }
            return _pago(finca, trabajador, seleccion, kilosPago, estado.data!);
          },
        ),
      ],
    );
  }

  Widget _pago(
    FincaModel finca,
    TrabajadorModel trabajador,
    List<RecoleccionLiquidacion> seleccion,
    double kilos,
    CuentaDeudas cuenta,
  ) {
    final precio = leerPrecioPorKilo(_precio.text);
    final total = precio == null ? null : calcularPago(kilos, precio);
    final plan =
        total != null && montoLiquidacionValido(total)
            ? cuenta.calcular((total * 100).round())
            : null;

    return PanelLiquidacion(
      child: Form(
        key: _formulario,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pago de la recolección',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _precio,
              enabled: !_ocupado,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [
                FormateadorNumeroColombia(maxEnteros: 10),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Precio por kilo (COP)',
                prefixIcon: Icon(Icons.payments_outlined),
                hintText: 'Ej. 850 o 850,50',
              ),
              validator: (valor) {
                final precio = leerPrecioPorKilo(valor ?? '');
                if (precio == null) {
                  return 'Ingresa un precio mayor a cero con hasta dos decimales.';
                }
                final monto = calcularPago(kilos, precio);
                return montoLiquidacionValido(monto)
                    ? null
                    : 'Revisa el precio y los kilos. El total debe ser positivo y válido.';
              },
            ),
            const SizedBox(height: 12),
            if (plan != null)
              DesglosePagoLiquidacion(
                bruto: plan.bruto / 100,
                descontado: plan.descontado / 100,
                saldo: plan.cuenta.saldo / 100,
                descuentos: plan.descuentos,
              )
            else if (cuenta.saldo > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Saldo de deudas ${formatoCOP(cuenta.saldo / 100)}',
                ),
              ),
            TotalLiquidacion(
              etiqueta: 'Total neto a pagar',
              valor: plan == null ? '—' : formatoCOP(plan.neto / 100),
              icono: Icons.payments_outlined,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed:
                  _ocupado
                      ? null
                      : () => _confirmar(
                        finca,
                        trabajador,
                        seleccion,
                        kilos,
                        cuenta,
                      ),
              style: FilledButton.styleFrom(
                backgroundColor: verdeLiquidacion,
                minimumSize: const Size.fromHeight(48),
              ),
              icon:
                  _ocupado
                      ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.receipt_long_outlined),
              label: Text(_ocupado ? 'Procesando…' : 'Revisar liquidación'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmar(
    FincaModel finca,
    TrabajadorModel trabajador,
    List<RecoleccionLiquidacion> recolecciones,
    double kilos,
    CuentaDeudas cuenta,
  ) async {
    if (_ocupado || !_formulario.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final precio = leerPrecioPorKilo(_precio.text)!;
    final plan = cuenta.calcular((calcularPago(kilos, precio) * 100).round());
    final registro = Liquidacion(
      trabajadorId: trabajador.id!,
      trabajador: trabajador.nombre,
      fincaId: finca.id!,
      finca: finca.nombre,
      fecha: DateTime.now().toUtc(),
      kilos: kilos,
      precio: precio,
      total: plan.neto / 100,
      bruto: plan.bruto / 100,
      descontado: plan.descontado / 100,
      saldoDeuda: plan.cuenta.saldo / 100,
      descuentos: plan.descuentos,
      registros: recolecciones.length,
      recolecciones: List.unmodifiable(recolecciones),
    );
    setState(() => _ocupado = true);
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Confirmar liquidación'),
              scrollable: true,
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TotalLiquidacion(
                    etiqueta: 'Total neto a pagar',
                    valor: formatoCOP(registro.total),
                    icono: Icons.payments_outlined,
                  ),
                  const SizedBox(height: 8),
                  DesglosePagoLiquidacion(
                    bruto: registro.totalBruto,
                    descontado: registro.descontado,
                    saldo: registro.saldoDeuda,
                    descuentos: registro.descuentos,
                  ),
                  DatosLiquidacion(registro),
                  Text(
                    widget.operaciones == null
                        ? 'Las recolecciones incluidas pasarán al historial de liquidaciones.'
                        : 'La liquidación se guardará en el teléfono. Espera la confirmación antes de pagar o emitir el comprobante.',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: verdeLiquidacion,
                  ),
                  child: Text(
                    widget.operaciones == null
                        ? 'Confirmar y liquidar'
                        : 'Guardar liquidación',
                  ),
                ),
              ],
            ),
      );
      if (confirmado != true || !mounted) return;
      if (widget.operaciones case final operaciones?) {
        await operaciones.guardarLiquidacion(registro, cuenta.revision, {
          for (final cosecha in recolecciones)
            if (cosecha.registradaEn == null) cosecha.id,
        });
        if (!mounted) return;
        _seleccionarTrabajador(null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Liquidación guardada en el teléfono. Te avisaremos cuando se confirme.',
            ),
          ),
        );
        return;
      }
      final guardado = await _servicio!.guardar(
        registro,
        revisionDeudas: cuenta.revision,
      );
      if (!mounted) return;
      _seleccionarTrabajador(null);
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => DetalleLiquidacionScreen(registro: guardado),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              mensajeErrorLiquidacion(error, 'guardar la liquidación'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }
}
