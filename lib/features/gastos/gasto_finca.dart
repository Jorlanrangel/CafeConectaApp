import 'package:timezone/timezone.dart' as tz;

import '../../core/formatos_colombia.dart';

import '../Calendario de actividades/tarea.dart' show diaCivil, zonaBogota;
import '../liquidacion/liquidacion.dart';

enum CategoriaGasto {
  abono('Abono'),
  trabajosManuales('Trabajos manuales'),
  pagosObreros('Pagos a obreros'),
  envio('Gastos de envío'),
  fertilizante('Fertilizante'),
  comida('Comida'),
  otros('Otros');

  const CategoriaGasto(this.etiqueta);
  final String etiqueta;
}

const mesesGastos = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

String fechaGasto(DateTime fecha) =>
    '${fecha.day} ${mesesGastos[fecha.month - 1].substring(0, 3).toLowerCase()} ${fecha.year}';

int? leerCentavosGasto(String texto) {
  final normalizado = normalizarNumeroColombia(texto, maxEnteros: 10);
  if (normalizado == null) return null;
  final partes = normalizado.split('.');
  final entero = int.parse(partes.first);
  final fraccion = (partes.length == 2 ? partes.last : '').padRight(2, '0');
  final centavos = entero * 100 + int.parse(fraccion);
  return centavos > 0 ? centavos : null;
}

class GastoFinca {
  const GastoFinca({
    required this.fecha,
    required this.categoria,
    required this.concepto,
    required this.centavos,
    this.liquidacionId,
  });

  static GastoFinca? desdeDatos(Map<String, dynamic> datos) {
    final textoFecha = datos['fecha'];
    final fecha = textoFecha is String ? DateTime.tryParse(textoFecha) : null;
    final centavos = datos['centavos'];
    if (fecha == null || centavos is! int || centavos <= 0) return null;
    return GastoFinca(
      fecha: diaCivil(fecha),
      centavos: centavos,
      categoria:
          CategoriaGasto.values
              .where((categoria) => categoria.name == datos['categoria'])
              .firstOrNull ??
          CategoriaGasto.otros,
      concepto: datos['concepto'] is String ? datos['concepto'] as String : '',
    );
  }

  static GastoFinca? desdeLiquidacion(Liquidacion registro) {
    final fecha = registro.fecha;
    final monto = registro.total;
    if (fecha == null || monto == null || !montoLiquidacionValido(monto)) {
      return null;
    }
    final centavos = (monto * 100).round();
    if (centavos == 0) return null;
    return GastoFinca(
      fecha: diaCivil(tz.TZDateTime.from(fecha, zonaBogota)),
      categoria: CategoriaGasto.pagosObreros,
      concepto:
          registro.trabajador.isEmpty
              ? 'Liquidación de cosecha'
              : 'Liquidación de cosecha · ${registro.trabajador}',
      centavos: centavos,
      liquidacionId: registro.id,
    );
  }

  final DateTime fecha;
  final CategoriaGasto categoria;
  final String concepto;
  final int centavos;
  final String? liquidacionId;
  String get origen =>
      liquidacionId == null ? 'Registro manual' : 'Liquidación de cosecha';

  Map<String, dynamic> toMap() => {
    'fecha': diaCivil(fecha).toIso8601String(),
    'categoria': categoria.name,
    'concepto': concepto,
    'centavos': centavos,
  };
}

class ResumenGastosFinca {
  ResumenGastosFinca(
    Iterable<GastoFinca> gastos, {
    required this.anio,
    required this.mes,
  }) {
    gastosAnio =
        gastos.where((gasto) => gasto.fecha.year == anio).toList()
          ..sort((a, b) => b.fecha.compareTo(a.fecha));
    gastosMes = gastosAnio.where((gasto) => gasto.fecha.month == mes).toList();
    for (final gasto in gastosAnio) {
      porMes[gasto.fecha.month - 1] += gasto.centavos;
      porCategoriaAnio[gasto.categoria] =
          porCategoriaAnio[gasto.categoria]! + gasto.centavos;
      if (gasto.fecha.month == mes) {
        porCategoriaMes[gasto.categoria] =
            porCategoriaMes[gasto.categoria]! + gasto.centavos;
      }
    }
  }

  final int anio;
  final int mes;
  late final List<GastoFinca> gastosAnio;
  late final List<GastoFinca> gastosMes;
  final porMes = List.filled(12, 0);
  final porCategoriaAnio = {
    for (final categoria in CategoriaGasto.values) categoria: 0,
  };
  final porCategoriaMes = {
    for (final categoria in CategoriaGasto.values) categoria: 0,
  };

  int get totalAnio => porMes.fold(0, (suma, monto) => suma + monto);
  int get totalMes => porMes[mes - 1];
  String get etiquetaMes => '${mesesGastos[mes - 1]} $anio';
}
