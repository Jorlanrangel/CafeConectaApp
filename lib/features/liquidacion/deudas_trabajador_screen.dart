import 'package:flutter/material.dart';

import '../../core/formateador_numero_colombia.dart';

import '../../fincas/finca_model.dart';
import '../recoleccion/trabajador_model.dart';
import 'deudas_trabajador.dart';
import 'historial_deudas.dart';
import 'historial_deudas_widget.dart';
import 'liquidacion.dart' show Liquidacion, leerPrecioPorKilo;
import 'liquidacion_widgets.dart';
import 'liquidaciones_service.dart';

class DeudasTrabajadorScreen extends StatefulWidget {
  const DeudasTrabajadorScreen({
    super.key,
    this.verHistorial = false,
    this.fincaId,
    this.trabajadorId,
  });

  final bool verHistorial;
  final String? fincaId;
  final String? trabajadorId;

  @override
  State<DeudasTrabajadorScreen> createState() => _DeudasTrabajadorScreenState();
}

class _DeudasTrabajadorScreenState extends State<DeudasTrabajadorScreen> {
  late final _servicio = LiquidacionesService.paraUsuarioActual();
  late var _fincas = _servicio?.fincas();
  Stream<List<TrabajadorModel>>? _trabajadores;
  Stream<CuentaDeudas>? _deudas;
  Stream<List<Liquidacion>>? _liquidaciones;
  String? _fincaId;
  String? _trabajadorId;
  bool _guardando = false;
  TipoDeuda _tipo = TipoDeuda.adelanto;
  final _monto = TextEditingController();
  final _concepto = TextEditingController();
  final _formulario = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _fincaId = widget.fincaId;
    _trabajadorId = widget.trabajadorId;
    if (_fincaId case final id?) {
      _trabajadores = _servicio?.trabajadores(id);
    }
    if (_trabajadorId case final id?) {
      _cargarDeudas(id);
    }
  }

  @override
  void dispose() {
    _monto.dispose();
    _concepto.dispose();
    super.dispose();
  }

  void _seleccionarFinca(String? id) => setState(() {
    _fincaId = id;
    _trabajadorId = null;
    _trabajadores = id == null ? null : _servicio!.trabajadores(id);
    _deudas = null;
    _liquidaciones = null;
    _limpiarFormulario();
  });

  void _seleccionarTrabajador(String? id) => setState(() {
    _trabajadorId = id;
    _cargarDeudas(id);
    _limpiarFormulario();
  });

  void _cargarDeudas(String? id) {
    _deudas = id == null ? null : _servicio?.deudas(id);
    _liquidaciones =
        widget.verHistorial && id != null
            ? _servicio?.historial(trabajadorId: id)
            : null;
  }

  void _limpiarFormulario() {
    _formulario.currentState?.reset();
    _monto.clear();
    _concepto.clear();
    _tipo = TipoDeuda.adelanto;
  }

  @override
  Widget build(BuildContext context) => MarcoLiquidacion(
    titulo: widget.verHistorial ? 'Ver deudas' : 'Deudas de trabajador',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (_servicio == null)
          EstadoPanelLiquidacion(
            texto:
                widget.verHistorial
                    ? 'Inicia sesión para ver las deudas.'
                    : 'Inicia sesión para registrar las deudas.',
          )
        else
          StreamBuilder<List<FincaModel>>(
            stream: _fincas,
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.hasError) {
                return _estado(
                  snapshot,
                  'cargar las fincas',
                  () => setState(() => _fincas = _servicio.fincas()),
                );
              }
              final fincas =
                  snapshot.data!.where((finca) => finca.id != null).toList();
              if (fincas.isEmpty) {
                return const EstadoPanelLiquidacion(
                  texto: 'Agrega una finca para registrar deudas.',
                );
              }
              final fincaId =
                  fincas.any((finca) => finca.id == _fincaId) ? _fincaId : null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelLiquidacion(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(fincaId),
                      value: fincaId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Finca',
                        prefixIcon: Icon(Icons.landscape_outlined),
                      ),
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
                      onChanged: _guardando ? null : _seleccionarFinca,
                    ),
                  ),
                  if (fincaId != null) ...[
                    const SizedBox(height: 12),
                    _seleccionTrabajador(fincaId),
                  ],
                ],
              );
            },
          ),
      ],
    ),
  );

  Widget _seleccionTrabajador(
    String fincaId,
  ) => StreamBuilder<List<TrabajadorModel>>(
    key: ValueKey(fincaId),
    stream: _trabajadores,
    builder: (context, snapshot) {
      if (!snapshot.hasData || snapshot.hasError) {
        return _estado(
          snapshot,
          'cargar los trabajadores',
          () =>
              setState(() => _trabajadores = _servicio!.trabajadores(fincaId)),
        );
      }
      final trabajadores =
          snapshot.data!.where((trabajador) => trabajador.id != null).toList();
      if (trabajadores.isEmpty) {
        return const EstadoPanelLiquidacion(
          texto: 'Esta finca no tiene trabajadores registrados.',
        );
      }
      final id =
          trabajadores.any((trabajador) => trabajador.id == _trabajadorId)
              ? _trabajadorId
              : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelLiquidacion(
            child: DropdownButtonFormField<String>(
              key: ValueKey(id),
              value: id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Trabajador',
                prefixIcon: Icon(Icons.person_outline),
              ),
              items: [
                for (final trabajador in trabajadores)
                  DropdownMenuItem(
                    value: trabajador.id,
                    child: Text(
                      nombreTrabajador(trabajador.nombre),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _guardando ? null : _seleccionarTrabajador,
            ),
          ),
          if (id != null) ...[const SizedBox(height: 12), _cuenta(fincaId, id)],
        ],
      );
    },
  );

  Widget _cuenta(
    String fincaId,
    String trabajadorId,
  ) => StreamBuilder<CuentaDeudas>(
    key: ValueKey(trabajadorId),
    stream: _deudas,
    builder: (context, snapshot) {
      if (!snapshot.hasData || snapshot.hasError) {
        return _estado(
          snapshot,
          'cargar las deudas',
          () => setState(() => _deudas = _servicio!.deudas(trabajadorId)),
        );
      }
      final cuenta = snapshot.data!;
      if (widget.verHistorial) return _historial(trabajadorId, cuenta);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TotalLiquidacion(
            etiqueta: 'Saldo pendiente',
            valor: formatoCOP(cuenta.saldo / 100),
            icono: Icons.account_balance_wallet_outlined,
            detalle: 'Se descuenta al liquidar la recolección',
          ),
          const SizedBox(height: 12),
          _registro(fincaId, trabajadorId),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed:
                _guardando
                    ? null
                    : () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder:
                            (_) => DeudasTrabajadorScreen(
                              verHistorial: true,
                              fincaId: fincaId,
                              trabajadorId: trabajadorId,
                            ),
                      ),
                    ),
            icon: const Icon(Icons.history_rounded),
            label: const Text('Ver deudas'),
          ),
          const SizedBox(height: 18),
          Text(
            'Deudas pendientes',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: tintaLiquidacion,
            ),
          ),
          const SizedBox(height: 8),
          if (cuenta.pendientes.isEmpty)
            const EstadoPanelLiquidacion(texto: 'Este trabajador está al día.')
          else
            for (final deuda in cuenta.pendientes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PanelLiquidacion(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(
                      deuda.tipo == TipoDeuda.adelanto
                          ? Icons.payments_outlined
                          : Icons.shopping_bag_outlined,
                      color: verdeLiquidacion,
                    ),
                    title: Text(
                      deuda.concepto.isEmpty
                          ? deuda.tipo.etiqueta
                          : deuda.concepto,
                    ),
                    subtitle: Text(
                      '${deuda.tipo.etiqueta} · ${fechaLiquidacion(deuda.fecha)}'
                      '\nSaldo ${formatoCOP(deuda.saldoCentavos / 100)}'
                      '${deuda.saldoCentavos != deuda.montoCentavos ? ' · Original ${formatoCOP(deuda.montoCentavos / 100)}' : ''}',
                    ),
                  ),
                ),
              ),
        ],
      );
    },
  );

  Widget _historial(String trabajadorId, CuentaDeudas cuenta) =>
      StreamBuilder<List<Liquidacion>>(
        stream: _liquidaciones,
        builder: (context, snapshot) {
          if (!snapshot.hasData ||
              snapshot.hasError ||
              snapshot.connectionState == ConnectionState.waiting) {
            return _estado(
              snapshot,
              'cargar el historial de deudas',
              () => setState(
                () =>
                    _liquidaciones = _servicio!.historial(
                      trabajadorId: trabajadorId,
                    ),
              ),
            );
          }
          return HistorialDeudasTrabajador(
            historial: historialDeudasTrabajador(cuenta, snapshot.data!),
          );
        },
      );

  Widget _registro(String fincaId, String trabajadorId) => PanelLiquidacion(
    child: Form(
      key: _formulario,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Registrar deuda',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<TipoDeuda>(
            value: _tipo,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Tipo de deuda'),
            items: [
              for (final tipo in TipoDeuda.values)
                DropdownMenuItem(value: tipo, child: Text(tipo.etiqueta)),
            ],
            onChanged:
                _guardando ? null : (tipo) => setState(() => _tipo = tipo!),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _concepto,
            enabled: !_guardando,
            maxLength: 120,
            decoration: InputDecoration(
              labelText:
                  _tipo == TipoDeuda.productos
                      ? 'Productos encargados'
                      : 'Concepto (opcional)',
            ),
            validator:
                (texto) =>
                    _tipo == TipoDeuda.productos && (texto ?? '').trim().isEmpty
                        ? 'Indica los productos encargados.'
                        : null,
          ),
          TextFormField(
            controller: _monto,
            enabled: !_guardando,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [FormateadorNumeroColombia(maxEnteros: 10)],
            decoration: const InputDecoration(
              labelText: 'Valor (COP)',
              prefixIcon: Icon(Icons.payments_outlined),
            ),
            validator:
                (texto) =>
                    leerPrecioPorKilo(texto ?? '') == null
                        ? 'Ingresa un monto mayor a cero con hasta dos decimales.'
                        : null,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: verdeLiquidacion,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed:
                _guardando ? null : () => _guardar(fincaId, trabajadorId),
            icon: const Icon(Icons.add_circle_outline),
            label: Text(_guardando ? 'Guardando…' : 'Guardar deuda'),
          ),
        ],
      ),
    ),
  );

  Widget _estado(
    AsyncSnapshot<Object?> snapshot,
    String accion,
    VoidCallback reintentar,
  ) =>
      snapshot.hasError
          ? EstadoPanelLiquidacion(
            texto: mensajeErrorLiquidacion(snapshot.error!, accion),
            reintentar: reintentar,
          )
          : const EstadoPanelLiquidacion(texto: 'Cargando…', cargando: true);

  Future<void> _guardar(String fincaId, String trabajadorId) async {
    if (_guardando || !_formulario.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);
    String mensaje;
    try {
      await _servicio!.registrarDeuda(
        fincaId: fincaId,
        trabajadorId: trabajadorId,
        tipo: _tipo,
        concepto: _concepto.text.trim(),
        montoCentavos: (leerPrecioPorKilo(_monto.text)! * 100).round(),
      );
      mensaje = 'Deuda registrada.';
      if (mounted) _limpiarFormulario();
    } catch (error) {
      mensaje = mensajeErrorLiquidacion(error, 'registrar la deuda');
    }
    if (!mounted) return;
    setState(() => _guardando = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(mensaje)));
  }
}
