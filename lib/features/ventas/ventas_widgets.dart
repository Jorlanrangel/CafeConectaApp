import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';

import 'resumen_ventas.dart';
import 'ventas_model.dart';

const ventasFondo = Color(0xFFF5F7F0);
const ventasVerde = Color(0xFF28613E);
const ventasTinta = Color(0xFF20352A);
const ventasTenue = Color(0xFF526458);
const ventasBorde = Color(0xFFDCE7DA);
const ventasHoja = Color(0xFFE7F1E4);
const ventasCereza = Color(0xFFA63340);
const ventasOcre = Color(0xFF855117);

const tiposCafeVenta = ['Café Bueno', 'Pasilla', 'Raspa'];

IconData iconoEstadoCafeVenta(EstadoCafeVenta? estado) => switch (estado) {
  EstadoCafeVenta.seco => Icons.wb_sunny_outlined,
  EstadoCafeVenta.verde => Icons.water_drop_outlined,
  null => Icons.help_outline,
};

class EtiquetaEstadoCafeVenta extends StatelessWidget {
  const EtiquetaEstadoCafeVenta(this.estado, {super.key});

  final EstadoCafeVenta? estado;

  @override
  Widget build(BuildContext context) {
    final color = switch (estado) {
      EstadoCafeVenta.seco => ventasOcre,
      EstadoCafeVenta.verde => ventasVerde,
      null => ventasTenue,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconoEstadoCafeVenta(estado), color: color, size: 15),
          const SizedBox(width: 5),
          Text(
            estado?.etiqueta ?? 'Estado sin registrar',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

String fechaVenta(DateTime? fecha) {
  if (fecha == null) return 'Sin fecha registrada';
  final local = fecha.toLocal();
  return '${local.day} ${mesesVentas[local.month - 1]} ${local.year}';
}

String compradorVenta(String nombre) =>
    nombre.isEmpty ? 'Comprador sin registrar' : nombre;

String fincaVenta(String nombre) =>
    nombre.isEmpty ? 'Finca sin nombre' : nombre;

double? leerNumeroVenta(String entrada) {
  final numero = leerNumeroColombia(entrada, maxEnteros: 10);
  return numero != null && numero > 0 ? numero : null;
}

class PanelVentas extends StatelessWidget {
  const PanelVentas({
    super.key,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
    required this.child,
  });

  final EdgeInsetsGeometry padding;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: color,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: color == Colors.white ? ventasBorde : color),
    ),
    child: Padding(padding: padding, child: child),
  );
}

class TituloVentas extends StatelessWidget {
  const TituloVentas(this.titulo, {super.key, this.icono});

  final String titulo;
  final IconData? icono;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icono != null) ...[
        Icon(icono, size: 21, color: ventasVerde),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: Text(
          titulo,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: ventasTinta,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}

class EstadoVentas extends StatelessWidget {
  const EstadoVentas({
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
  Widget build(BuildContext context) => PanelVentas(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (cargando)
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icono, color: ventasVerde, size: 22),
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
