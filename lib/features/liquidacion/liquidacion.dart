import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/formatos_colombia.dart';

import 'deudas_trabajador.dart';

class RecoleccionLiquidacion {
  const RecoleccionLiquidacion({
    required this.id,
    required this.lote,
    required this.fecha,
    required this.kilos,
    this.registradaEn,
  });

  factory RecoleccionLiquidacion.fromMap(
    Map<String, dynamic> datos,
    String id,
  ) {
    return RecoleccionLiquidacion(
      id: id,
      lote: _texto(datos['loteNombre']),
      fecha: _fecha(datos['fecha']),
      kilos: _numero(datos['kilos']),
      registradaEn: _fecha(datos['registradaEn']),
    );
  }

  final String id;
  final String lote;
  final DateTime? fecha;
  final double? kilos;
  final DateTime? registradaEn;

  bool get liquidable => (kilos ?? 0) > 0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'loteNombre': lote,
    'fecha': fecha?.toIso8601String(),
    'kilos': kilos,
    if (registradaEn != null)
      'registradaEn': registradaEn!.toUtc().toIso8601String(),
  };
}

class Liquidacion {
  const Liquidacion({
    this.id = '',
    required this.trabajadorId,
    required this.trabajador,
    required this.fincaId,
    required this.finca,
    required this.fecha,
    required this.kilos,
    required this.precio,
    required this.total,
    required this.registros,
    required this.recolecciones,
    this.bruto,
    this.descontado = 0,
    this.saldoDeuda = 0,
    this.descuentos = const [],
  });

  factory Liquidacion.fromMap(String id, Map<String, dynamic> datos) {
    final detalle = datos['recolecciones'];
    final recolecciones = <RecoleccionLiquidacion>[
      if (detalle is List)
        for (final item in detalle)
          if (item is Map<String, dynamic>)
            RecoleccionLiquidacion.fromMap(item, _texto(item['id'])),
    ]..sort(ordenarRecolecciones);
    final registros = _numero(datos['registros']);
    final descuentos = datos['descuentosDeuda'];
    return Liquidacion(
      id: id,
      trabajadorId: _texto(datos['trabajadorId']),
      trabajador: _texto(datos['trabajadorNombre']),
      fincaId: _texto(datos['fincaId']),
      finca: _texto(datos['fincaNombre']),
      fecha: _fecha(datos['fecha']),
      kilos: _numero(datos['totalKilos']),
      precio: _numero(datos['precioPorKg']),
      total: _numero(datos['totalPagar']),
      bruto: _numero(datos['totalBruto']),
      descontado: _numero(datos['totalDescontado']) ?? 0,
      saldoDeuda: _numero(datos['saldoDeuda']) ?? 0,
      descuentos: List.unmodifiable([
        if (descuentos is List)
          for (final item in descuentos)
            if (item is Map<String, dynamic>) DescuentoDeuda.fromMap(item),
      ]),
      registros:
          registros?.toInt() ?? (detalle is List ? recolecciones.length : null),
      recolecciones: List.unmodifiable(recolecciones),
    );
  }

  final String id;
  final String trabajadorId;
  final String trabajador;
  final String fincaId;
  final String finca;
  final DateTime? fecha;
  final double? kilos;
  final double? precio;
  final double? total;
  final double? bruto;
  final double descontado;
  final double saldoDeuda;
  final List<DescuentoDeuda> descuentos;
  double? get totalBruto => bruto ?? total;
  final int? registros;
  final List<RecoleccionLiquidacion> recolecciones;

  Map<String, dynamic> toMap() => {
    'trabajadorId': trabajadorId,
    'trabajadorNombre': trabajador,
    'fincaId': fincaId,
    'fincaNombre': finca,
    'fecha': fecha?.toIso8601String(),
    'totalKilos': kilos,
    'precioPorKg': precio,
    'totalPagar': total,
    'totalBruto': totalBruto,
    'totalDescontado': descontado,
    'saldoDeuda': saldoDeuda,
    'descuentosDeuda':
        descuentos.map((descuento) => descuento.toMap()).toList(),
    'registros': registros,
    'recolecciones': [for (final cosecha in recolecciones) cosecha.toMap()],
  };
}

String _texto(Object? dato) => dato is String ? dato.trim() : '';

DateTime? _fecha(Object? dato) => switch (dato) {
  Timestamp timestamp => timestamp.toDate(),
  String texto => DateTime.tryParse(texto),
  _ => null,
};

double? _numero(Object? dato) {
  final valor = switch (dato) {
    num numero => numero.toDouble(),
    String texto => double.tryParse(texto.trim().replaceAll(',', '.')),
    _ => null,
  };
  return valor != null && valor.isFinite && valor >= 0 ? valor : null;
}

int compararFechas(DateTime? a, DateTime? b) {
  if (a == null) return b == null ? 0 : 1;
  return b == null ? -1 : b.compareTo(a);
}

int ordenarRecolecciones(RecoleccionLiquidacion a, RecoleccionLiquidacion b) {
  final orden = compararFechas(a.fecha, b.fecha);
  return orden == 0 ? a.id.compareTo(b.id) : orden;
}

String normalizarBusqueda(String texto) => texto
    .trim()
    .toLowerCase()
    .replaceAll(RegExp('[áàä]'), 'a')
    .replaceAll(RegExp('[éèë]'), 'e')
    .replaceAll(RegExp('[íìï]'), 'i')
    .replaceAll(RegExp('[óòö]'), 'o')
    .replaceAll(RegExp('[úùü]'), 'u')
    .replaceAll('ñ', 'n');

double? leerPrecioPorKilo(String entrada) {
  final valor = leerNumeroColombia(entrada, maxEnteros: 10);
  return valor != null && valor > 0 ? valor : null;
}

double calcularPago(double kilos, double precio) {
  final centavos = kilos * precio * 100;
  return centavos.isFinite ? centavos.roundToDouble() / 100 : double.infinity;
}

bool montoLiquidacionValido(double monto) =>
    monto.isFinite && monto > 0 && monto <= 10000000000000;
