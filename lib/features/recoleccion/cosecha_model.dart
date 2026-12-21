import 'package:cloud_firestore/cloud_firestore.dart';

class CosechaModel {
  final String? id;
  final String fincaId;
  final String fincaNombre;
  final String loteId;
  final String loteNombre;
  final String trabajadorId;
  final String trabajadorNombre;
  final double kilos;
  final DateTime? fecha;
  final DateTime? registradaEn;

  const CosechaModel({
    this.id,
    required this.fincaId,
    required this.fincaNombre,
    required this.loteId,
    required this.loteNombre,
    required this.trabajadorId,
    required this.trabajadorNombre,
    required this.kilos,
    required this.fecha,
    this.registradaEn,
  });

  Map<String, dynamic> toMap() => {
    'fincaId': fincaId,
    'fincaNombre': fincaNombre,
    'loteId': loteId,
    'loteNombre': loteNombre,
    'trabajadorId': trabajadorId,
    'trabajadorNombre': trabajadorNombre,
    'kilos': kilos,
    'fecha': fecha?.toIso8601String(),
    if (registradaEn != null) 'registradaEn': Timestamp.fromDate(registradaEn!),
  };

  factory CosechaModel.fromMap(Map<String, dynamic> map, String id) =>
      CosechaModel(
        id: id,
        fincaId: map['fincaId'] ?? '',
        fincaNombre: map['fincaNombre'] ?? '',
        loteId: map['loteId'] ?? '',
        loteNombre: map['loteNombre'] ?? '',
        trabajadorId: map['trabajadorId'] ?? '',
        trabajadorNombre: map['trabajadorNombre'] ?? '',
        kilos: switch (map['kilos']) {
          num kilos => kilos.toDouble(),
          String kilos =>
            double.tryParse(kilos.trim().replaceAll(',', '.')) ?? 0,
          _ => 0,
        },
        fecha: switch (map['fecha']) {
          String fecha => DateTime.tryParse(fecha),
          Timestamp fecha => fecha.toDate(),
          _ => null,
        },
        registradaEn: switch (map['registradaEn']) {
          Timestamp marca => marca.toDate().toUtc(),
          _ => null,
        },
      );
}
