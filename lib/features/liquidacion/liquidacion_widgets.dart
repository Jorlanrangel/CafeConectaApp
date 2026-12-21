import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/formatos_colombia.dart';
import '../Calendario de actividades/tarea.dart' show zonaBogota;
import 'liquidacion.dart';
import 'deudas_trabajador.dart';
import 'semanas_liquidacion.dart';

export '../../core/formatos_colombia.dart' show formatoCOP;

const verdeLiquidacion = Color(0xFF28613E);
const fondoLiquidacion = Color(0xFFF5F7F0);
const bordeLiquidacion = Color(0xFFDCE7DA);
const claroLiquidacion = Color(0xFFE7F1E4);
const tintaLiquidacion = Color(0xFF20352A);
const tenueLiquidacion = Color(0xFF526458);

String formatoKilos(double? valor) =>
    valor == null ? 'Sin dato' : '${formatoNumero(valor)} kg';

String fechaLiquidacion(DateTime? fecha) {
  if (fecha == null) return 'Sin fecha';
  const meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  final local = tz.TZDateTime.from(fecha, zonaBogota);
  return '${local.day} ${meses[local.month - 1]} ${local.year}';
}

String nombreTrabajador(String nombre) =>
    nombre.isEmpty ? 'Trabajador sin nombre' : nombre;

String nombreFincaLiquidacion(String nombre) =>
    nombre.isEmpty ? 'Finca sin nombre' : nombre;

class MarcoLiquidacion extends StatelessWidget {
  const MarcoLiquidacion({
    super.key,
    required this.titulo,
    required this.child,
  });

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: fondoLiquidacion,
    appBar: AppBar(
      backgroundColor: fondoLiquidacion,
      foregroundColor: tintaLiquidacion,
      title: Text(titulo),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: child,
        ),
      ),
    ),
  );
}

class PanelLiquidacion extends StatelessWidget {
  const PanelLiquidacion({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: bordeLiquidacion),
    ),
    child: Padding(padding: padding, child: child),
  );
}

class EstadoPanelLiquidacion extends StatelessWidget {
  const EstadoPanelLiquidacion({
    super.key,
    required this.texto,
    this.icono = Icons.info_outline,
    this.cargando = false,
    this.reintentar,
  });

  final String texto;
  final IconData icono;
  final bool cargando;
  final VoidCallback? reintentar;

  @override
  Widget build(BuildContext context) => PanelLiquidacion(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cargando)
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icono, color: verdeLiquidacion, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(texto)),
          ],
        ),
        if (reintentar != null)
          TextButton.icon(
            onPressed: reintentar,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
      ],
    ),
  );
}

class TotalLiquidacion extends StatelessWidget {
  const TotalLiquidacion({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.icono,
    this.detalle,
  });

  final String etiqueta;
  final String valor;
  final IconData icono;
  final String? detalle;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: verdeLiquidacion,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etiqueta, style: const TextStyle(color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                  valor,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (detalle != null)
                  Text(detalle!, style: const TextStyle(color: Colors.white)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(icono, color: Colors.white, size: 26),
        ],
      ),
    ),
  );
}

class TablaSemanaLiquidacion extends StatelessWidget {
  const TablaSemanaLiquidacion(this.semana, {super.key});

  final SemanaLiquidacion semana;

  @override
  Widget build(BuildContext context) => PanelLiquidacion(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        ColoredBox(
          color: claroLiquidacion,
          child: ListTile(
            leading: const Icon(
              Icons.date_range_outlined,
              color: verdeLiquidacion,
            ),
            title: Text(
              semana.etiqueta,
              style: const TextStyle(
                color: tintaLiquidacion,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        _fila('Día', 'Peso', negrita: true, reserva: 40),
        for (final dia in semana.dias)
          if (dia.registros.isEmpty)
            _fila(dia.etiqueta, formatoKilos(0), reserva: 40)
          else
            ExpansionTile(
              dense: true,
              shape: const Border(),
              collapsedShape: const Border(),
              title: _fila(dia.etiqueta, formatoKilos(dia.kilos), margen: 0),
              children: [
                for (final registro in dia.registros)
                  ColoredBox(
                    color: fondoLiquidacion,
                    child: _fila(
                      registro.lote.isEmpty ? 'Lote sin nombre' : registro.lote,
                      formatoKilos(registro.kilos),
                      margen: 24,
                    ),
                  ),
              ],
            ),
        ColoredBox(
          color: fondoLiquidacion,
          child: _fila(
            semana.etiquetaTotal,
            formatoKilos(semana.kilos),
            negrita: true,
            reserva: 40,
          ),
        ),
      ],
    ),
  );
}

Widget _fila(
  String concepto,
  String valor, {
  bool negrita = false,
  double margen = 16,
  double reserva = 0,
}) => Padding(
  padding: EdgeInsets.fromLTRB(margen, 8, margen + reserva, 8),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          concepto,
          style: TextStyle(
            color: tintaLiquidacion,
            fontWeight: negrita ? FontWeight.w700 : null,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          valor,
          textAlign: TextAlign.end,
          style: TextStyle(
            color: tintaLiquidacion,
            fontWeight: negrita ? FontWeight.w800 : null,
          ),
        ),
      ),
    ],
  ),
);

class DesglosePagoLiquidacion extends StatelessWidget {
  const DesglosePagoLiquidacion({
    super.key,
    required this.bruto,
    required this.descontado,
    required this.saldo,
    required this.descuentos,
  });

  final double? bruto;
  final double descontado;
  final double saldo;
  final List<DescuentoDeuda> descuentos;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _fila('Pago bruto', formatoCOP(bruto)),
      _fila('Descuento por deudas', formatoCOP(descontado), negrita: true),
      for (final descuento in descuentos)
        _fila(
          '${descuento.deuda.tipo.etiqueta}'
          '${descuento.deuda.concepto.isEmpty ? '' : '\n${descuento.deuda.concepto}'}',
          formatoCOP(descuento.centavos / 100),
        ),
      if (saldo > 0)
        _fila('Saldo para la próxima liquidación', formatoCOP(saldo)),
    ],
  );
}

class DatosLiquidacion extends StatelessWidget {
  const DatosLiquidacion(this.liquidacion, {super.key});

  final Liquidacion liquidacion;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _dato(
        Icons.person_outline,
        'Trabajador',
        nombreTrabajador(liquidacion.trabajador),
      ),
      _dato(
        Icons.landscape_outlined,
        'Finca',
        nombreFincaLiquidacion(liquidacion.finca),
      ),
      _dato(Icons.event_outlined, 'Fecha', fechaLiquidacion(liquidacion.fecha)),
      _dato(Icons.scale_outlined, 'Kilos', formatoKilos(liquidacion.kilos)),
      _dato(
        Icons.payments_outlined,
        'Precio por kilo',
        formatoCOP(liquidacion.precio),
      ),
      _dato(
        Icons.list_alt_outlined,
        'Recolecciones',
        liquidacion.registros == null
            ? 'Sin dato'
            : formatoNumero(liquidacion.registros!),
      ),
    ],
  );

  Widget _dato(IconData icono, String etiqueta, String valor) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(icono, color: verdeLiquidacion),
    title: Text(etiqueta),
    subtitle: Text(valor, style: const TextStyle(color: tintaLiquidacion)),
  );
}
