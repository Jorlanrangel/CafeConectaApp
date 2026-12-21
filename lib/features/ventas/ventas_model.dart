import 'package:cloud_firestore/cloud_firestore.dart';

enum EstadoCafeVenta {
  seco('Seco'),
  verde('Verde (mojado)');

  const EstadoCafeVenta(this.etiqueta);

  final String etiqueta;
}

class ItemVenta {
  const ItemVenta({
    required this.tipoCafe,
    required this.latas,
    required this.precioPorLata,
    this.estadoCafe,
  });

  factory ItemVenta.fromMap(Map<String, dynamic> map) => ItemVenta(
    tipoCafe: _texto(map['tipoCafe']),
    latas: _cantidad(map['latas']) ?? 0,
    precioPorLata: _cantidad(map['precioPorLata']) ?? 0,
    estadoCafe:
        EstadoCafeVenta.values
            .where((estado) => estado.name == map['estadoCafe'])
            .firstOrNull,
  );

  final String tipoCafe;
  final double latas;
  final double precioPorLata;
  final EstadoCafeVenta? estadoCafe;

  double get subtotal => latas * precioPorLata;

  Map<String, dynamic> toMap() => {
    'tipoCafe': tipoCafe,
    if (estadoCafe != null) 'estadoCafe': estadoCafe!.name,
    'latas': latas,
    'precioPorLata': precioPorLata,
    'subtotal': subtotal,
  };
}

class VentaModel {
  const VentaModel({
    this.id,
    required this.fincaId,
    required this.fincaNombre,
    required this.vendedor,
    required this.items,
    required this.totalLatas,
    required this.totalPagar,
    required this.fecha,
  });

  factory VentaModel.fromMap(Map<String, dynamic> map, String id) {
    final datos = map['items'];
    final items = [
      if (datos is List)
        for (final item in datos)
          if (item is Map<String, dynamic>) ItemVenta.fromMap(item),
    ];
    final fecha = switch (map['fecha']) {
      String texto => DateTime.tryParse(texto),
      Timestamp marca => marca.toDate(),
      _ => null,
    };
    return VentaModel(
      id: id,
      fincaId: _texto(map['fincaId']),
      fincaNombre: _texto(map['fincaNombre']),
      vendedor: _texto(map['vendedor']),
      items: List.unmodifiable(items),
      totalLatas:
          _cantidad(map['totalLatas']) ??
          items.fold(0.0, (suma, item) => suma + item.latas),
      totalPagar:
          _cantidad(map['totalPagar']) ??
          items.fold(0.0, (suma, item) => suma + item.subtotal),
      fecha: fecha,
    );
  }

  final String? id;
  final String fincaId;
  final String fincaNombre;

  // Los registros existentes guardan el nombre del comprador en este campo.
  final String vendedor;
  final List<ItemVenta> items;
  final double totalLatas;
  final double totalPagar;
  final DateTime? fecha;

  String get comprador => vendedor;

  Map<String, dynamic> toMap() => {
    'fincaId': fincaId,
    'fincaNombre': fincaNombre,
    'vendedor': vendedor,
    'items': [for (final item in items) item.toMap()],
    'totalLatas': totalLatas,
    'totalPagar': totalPagar,
    'fecha': fecha?.toIso8601String(),
  };
}

String _texto(Object? valor) => valor is String ? valor.trim() : '';

double? _cantidad(Object? dato) {
  final valor = switch (dato) {
    num numero => numero.toDouble(),
    String texto => double.tryParse(texto.trim().replaceAll(',', '.')),
    _ => null,
  };
  return valor != null && valor.isFinite && valor >= 0 ? valor : null;
}
