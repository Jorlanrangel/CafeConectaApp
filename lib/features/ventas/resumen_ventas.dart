import 'dart:math' as math;

import 'ventas_model.dart';

enum PeriodoVentas {
  todo('Todo el historial'),
  mes('Este mes'),
  anio('Este año');

  const PeriodoVentas(this.etiqueta);
  final String etiqueta;

  bool incluye(DateTime? fecha, DateTime hoy) {
    if (this == todo) return true;
    final local = fecha?.toLocal();
    return local != null &&
        local.year == hoy.year &&
        (this == anio || local.month == hoy.month) &&
        !local.isAfter(hoy);
  }
}

String normalizarNombreVenta(String nombre) => nombre
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

const mesesVentas = [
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

typedef Compras = ({String nombre, double latas, double monto, int ventas});
typedef TipoVendido = ({String tipo, double latas, double monto});
typedef PuntoVenta = ({String etiqueta, double monto});

class ResumenVentas {
  const ResumenVentas({
    required this.monto,
    required this.latas,
    required this.cantidad,
    required this.mejorComprador,
    required this.porTipo,
    required this.evolucion,
    required this.etiquetaEvolucion,
  });

  factory ResumenVentas.calcular(
    List<VentaModel> ventas, {
    required PeriodoVentas periodo,
    required DateTime hoy,
  }) {
    final compradores = <String, Compras>{};
    final tipos = <String, TipoVendido>{};
    var monto = 0.0;
    var latas = 0.0;
    DateTime? fechaMasReciente;
    for (final venta in ventas) {
      monto += venta.totalPagar;
      latas += venta.totalLatas;
      final fecha = venta.fecha?.toLocal();
      if (fecha != null &&
          !fecha.isAfter(hoy) &&
          (fechaMasReciente == null || fecha.isAfter(fechaMasReciente))) {
        fechaMasReciente = fecha;
      }
      final nombre = normalizarNombreVenta(venta.comprador);
      if (nombre.isNotEmpty) {
        final anterior = compradores[nombre];
        compradores[nombre] = (
          nombre: anterior?.nombre ?? venta.comprador,
          latas: (anterior?.latas ?? 0) + venta.totalLatas,
          monto: (anterior?.monto ?? 0) + venta.totalPagar,
          ventas: (anterior?.ventas ?? 0) + 1,
        );
      }
      for (final item in venta.items) {
        final tipo = item.tipoCafe.isEmpty ? 'Sin tipo' : item.tipoCafe;
        final anterior = tipos[tipo];
        tipos[tipo] = (
          tipo: tipo,
          latas: (anterior?.latas ?? 0) + item.latas,
          monto: (anterior?.monto ?? 0) + item.subtotal,
        );
      }
    }

    final ranking =
        compradores.values.where((compras) => compras.latas > 0).toList()
          ..sort((a, b) {
            final porVolumen = b.latas.compareTo(a.latas);
            if (porVolumen != 0) return porVolumen;
            final monto = b.monto.compareTo(a.monto);
            return monto != 0
                ? monto
                : normalizarNombreVenta(
                  a.nombre,
                ).compareTo(normalizarNombreVenta(b.nombre));
          });
    final porTipo =
        tipos.values.toList()..sort((a, b) => b.latas.compareTo(a.latas));
    final mensual = periodo != PeriodoVentas.mes;
    final fin = periodo == PeriodoVentas.todo ? fechaMasReciente ?? hoy : hoy;
    final inicio = switch (periodo) {
      PeriodoVentas.todo => DateTime(fin.year, fin.month - 5),
      PeriodoVentas.anio => DateTime(hoy.year),
      PeriodoVentas.mes => DateTime(hoy.year, hoy.month),
    };
    final ultimoDia = DateTime(fin.year, fin.month + 1, 0).day;
    final cantidadPuntos = switch (periodo) {
      PeriodoVentas.todo => 6,
      PeriodoVentas.anio => hoy.month,
      PeriodoVentas.mes => (ultimoDia / 7).ceil(),
    };
    final montos = List.filled(cantidadPuntos, 0.0);
    for (final venta in ventas) {
      final fecha = venta.fecha?.toLocal();
      if (fecha == null || fecha.isBefore(inicio) || fecha.isAfter(hoy)) {
        continue;
      }
      final indice =
          mensual
              ? (fecha.year - inicio.year) * 12 + fecha.month - inicio.month
              : (fecha.day - 1) ~/ 7;
      if (indice >= 0 && indice < cantidadPuntos) {
        montos[indice] += venta.totalPagar;
      }
    }
    final evolucion = [
      for (var i = 0; i < cantidadPuntos; i++)
        (
          etiqueta:
              mensual
                  ? _mesAnio(DateTime(inicio.year, inicio.month + i))
                  : '${7 * i + 1}–${math.min(7 * (i + 1), ultimoDia)}',
          monto: montos[i],
        ),
    ];
    return ResumenVentas(
      monto: monto,
      latas: latas,
      cantidad: ventas.length,
      mejorComprador: ranking.firstOrNull,
      porTipo: List.unmodifiable(porTipo),
      evolucion: List.unmodifiable(evolucion),
      etiquetaEvolucion:
          mensual ? 'Ingresos por mes' : 'Ingresos por semana del mes',
    );
  }

  final double monto;
  final double latas;
  final int cantidad;
  final Compras? mejorComprador;
  final List<TipoVendido> porTipo;
  final List<PuntoVenta> evolucion;
  final String etiquetaEvolucion;

  double? get precioPromedio => latas > 0 ? monto / latas : null;
}

String _mesAnio(DateTime fecha) =>
    '${mesesVentas[fecha.month - 1]} ${(fecha.year % 100).toString().padLeft(2, '0')}';
