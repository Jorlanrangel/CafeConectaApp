import 'package:flutter/material.dart';

import '../../core/formateador_numero_colombia.dart';

import '../Calendario de actividades/tarea.dart' show diaCivil, hoyBogota;
import '../liquidacion/liquidacion_widgets.dart';
import '../liquidacion/liquidaciones_service.dart' show mensajeErrorLiquidacion;
import 'gasto_finca.dart';
import 'gastos_finca_service.dart';

class RegistrarGastoScreen extends StatefulWidget {
  const RegistrarGastoScreen({
    super.key,
    required this.fincaId,
    required this.finca,
    required this.fechaInicial,
    required this.servicio,
  });

  final String fincaId;
  final String finca;
  final DateTime fechaInicial;
  final GastosFincaService servicio;

  @override
  State<RegistrarGastoScreen> createState() => _RegistrarGastoScreenState();
}

class _RegistrarGastoScreenState extends State<RegistrarGastoScreen> {
  final _formulario = GlobalKey<FormState>();
  final _concepto = TextEditingController();
  final _monto = TextEditingController();
  late DateTime _fecha = widget.fechaInicial;
  CategoriaGasto? _categoria;
  bool _guardando = false;

  @override
  void dispose() {
    _concepto.dispose();
    _monto.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = hoyBogota();
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(1900),
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
    );
    if (fecha != null && mounted) setState(() => _fecha = diaCivil(fecha));
  }

  Future<void> _guardar() async {
    if (_guardando || !_formulario.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);
    try {
      await widget.servicio.guardar(
        widget.fincaId,
        GastoFinca(
          fecha: _fecha,
          categoria: _categoria!,
          concepto: _concepto.text.trim(),
          centavos: leerCentavosGasto(_monto.text)!,
        ),
      );
      if (mounted) Navigator.of(context).pop(_fecha);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ErrorGasto
                  ? error.mensaje
                  : mensajeErrorLiquidacion(error, 'guardar el gasto'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_guardando,
    child: MarcoLiquidacion(
      titulo: 'Registrar gasto',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PanelLiquidacion(
            child: Form(
              key: _formulario,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.finca,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: tintaLiquidacion,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<CategoriaGasto>(
                    value: _categoria,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Categoría',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: [
                      for (final categoria in CategoriaGasto.values)
                        DropdownMenuItem(
                          value: categoria,
                          child: Text(categoria.etiqueta),
                        ),
                    ],
                    onChanged:
                        _guardando
                            ? null
                            : (valor) => setState(() => _categoria = valor),
                    validator:
                        (valor) =>
                            valor == null ? 'Selecciona una categoría.' : null,
                  ),
                  if (_categoria == CategoriaGasto.pagosObreros)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Las liquidaciones de cosecha se agregan automáticamente.',
                        style: TextStyle(color: tenueLiquidacion),
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _concepto,
                    enabled: !_guardando,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Concepto',
                      hintText: 'Ej. Transporte de insumos',
                    ),
                    validator:
                        (texto) =>
                            (texto ?? '').trim().isEmpty
                                ? 'Escribe el concepto del gasto.'
                                : null,
                  ),
                  TextFormField(
                    controller: _monto,
                    enabled: !_guardando,
                    decoration: const InputDecoration(
                      labelText: 'Monto en pesos (COP)',
                      hintText: 'Ej. 25.000',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: const [
                      FormateadorNumeroColombia(maxEnteros: 10),
                    ],
                    validator:
                        (texto) =>
                            leerCentavosGasto(texto ?? '') == null
                                ? 'Ingresa un valor mayor a cero con hasta dos decimales.'
                                : null,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _guardando ? null : _elegirFecha,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text('Fecha · ${fechaGasto(_fecha)}'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _guardando ? null : _guardar,
                    style: FilledButton.styleFrom(
                      backgroundColor: verdeLiquidacion,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(_guardando ? 'Guardando…' : 'Guardar gasto'),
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
