import 'package:timezone/timezone.dart' as tz;

import '../Calendario de actividades/tarea.dart' show diaCivil, zonaBogota;
import '../gastos/gasto_finca.dart';
import '../liquidacion/liquidacion.dart';
import '../recoleccion/cosecha_model.dart';
import '../ventas/ventas_model.dart';

enum PeriodoFinca {
  dias('30 días'),
  meses('12 meses'),
  historico('Todo');

  const PeriodoFinca(this.etiqueta);
  final String etiqueta;
}

enum EscalaFinca { dia, mes, anio }

DateTime? _dia(DateTime? fecha) =>
    fecha == null ? null : diaCivil(tz.TZDateTime.from(fecha, zonaBogota));

double _positivo(double? valor) =>
    valor != null && valor.isFinite && valor > 0 ? valor : 0;

typedef CosechaEstadistica =
    ({
      DateTime? dia,
      String lote,
      String trabajadorId,
      String trabajador,
      double kilos,
    });

class DatosProduccionFinca {
  DatosProduccionFinca({
    required Iterable<CosechaModel> pendientes,
    required Iterable<Liquidacion> liquidaciones,
    required List<VentaModel> ventas,
    required List<GastoFinca> gastos,
    required int gastosInvalidos,
  }) : ventas = List.unmodifiable(ventas),
       gastos = List.unmodifiable([
         ...gastos,
         ...liquidaciones
             .map(GastoFinca.desdeLiquidacion)
             .whereType<GastoFinca>(),
       ]),
       incompletos =
           gastosInvalidos +
           liquidaciones
               .where(
                 (registro) =>
                     registro.total == null ||
                     (registro.total! != 0 &&
                         GastoFinca.desdeLiquidacion(registro) == null),
               )
               .length {
    final archivo = <String>{};
    final produccion = <CosechaEstadistica>[];
    for (final pago in liquidaciones) {
      double kilosDetalle = 0;
      for (final registro in pago.recolecciones) {
        final kilos = _positivo(registro.kilos);
        kilosDetalle += kilos;
        if (registro.id.isNotEmpty && !archivo.add(registro.id)) continue;
        if (kilos > 0) {
          produccion.add((
            dia: _dia(registro.fecha),
            lote: registro.lote,
            trabajadorId: pago.trabajadorId,
            trabajador: pago.trabajador,
            kilos: kilos,
          ));
        }
      }
      final agregado = _positivo(pago.kilos) - kilosDetalle;
      if (agregado > 0) {
        produccion.add((
          dia: null,
          lote: '',
          trabajadorId: pago.trabajadorId,
          trabajador: pago.trabajador,
          kilos: agregado,
        ));
      }
    }
    for (final cosecha in pendientes) {
      final kilos = _positivo(cosecha.kilos);
      if (archivo.contains(cosecha.id) || kilos == 0) continue;
      produccion.add((
        dia: _dia(cosecha.fecha),
        lote: cosecha.loteNombre,
        trabajadorId: cosecha.trabajadorId,
        trabajador: cosecha.trabajadorNombre,
        kilos: kilos,
      ));
    }
    cosechas = List.unmodifiable(produccion);
  }

  late final List<CosechaEstadistica> cosechas;
  final List<VentaModel> ventas;
  final List<GastoFinca> gastos;
  final int incompletos;
}

class PuntoFinca {
  PuntoFinca(this.fecha);
  final DateTime fecha;
  double kilos = 0;
  int ingresos = 0;
  int costos = 0;
  int get resultado => ingresos - costos;
}

class ResumenProduccionFinca {
  ResumenProduccionFinca(
    DatosProduccionFinca datos,
    PeriodoFinca periodo,
    DateTime hoy,
  ) : incompletos =
          datos.incompletos +
          datos.ventas.where((venta) => venta.fecha == null).length {
    final dias = [
      for (final cosecha in datos.cosechas) cosecha.dia,
      for (final venta in datos.ventas) _dia(venta.fecha),
      for (final gasto in datos.gastos) gasto.fecha,
    ];
    final primero = dias.whereType<DateTime>().fold(
      hoy,
      (a, b) => b.isBefore(a) ? b : a,
    );
    final inicio = switch (periodo) {
      PeriodoFinca.dias => hoy.subtract(const Duration(days: 29)),
      PeriodoFinca.meses => DateTime.utc(hoy.year, hoy.month - 11),
      PeriodoFinca.historico => primero,
    };
    escala =
        periodo == PeriodoFinca.dias
            ? EscalaFinca.dia
            : (hoy.year - inicio.year >= 3
                ? EscalaFinca.anio
                : EscalaFinca.mes);
    DateTime clave(DateTime dia) => switch (escala) {
      EscalaFinca.dia => dia,
      EscalaFinca.mes => DateTime.utc(dia.year, dia.month),
      EscalaFinca.anio => DateTime.utc(dia.year),
    };
    DateTime siguiente(DateTime dia) => switch (escala) {
      EscalaFinca.dia => dia.add(const Duration(days: 1)),
      EscalaFinca.mes => DateTime.utc(dia.year, dia.month + 1),
      EscalaFinca.anio => DateTime.utc(dia.year + 1),
    };
    final grupos = {
      for (var dia = clave(inicio); !dia.isAfter(hoy); dia = siguiente(dia))
        dia: PuntoFinca(dia),
    };
    bool incluye(DateTime dia) => !dia.isBefore(inicio) && !dia.isAfter(hoy);
    final lotes = <String, double>{};
    final trabajadores = <String, ({String nombre, double kilos})>{};
    for (final cosecha in datos.cosechas) {
      final dia = cosecha.dia;
      if (dia == null) {
        kilosSinFecha += cosecha.kilos;
        if (periodo != PeriodoFinca.historico) continue;
      } else {
        if (!incluye(dia)) continue;
        grupos[clave(dia)]!.kilos += cosecha.kilos;
      }
      kilos += cosecha.kilos;
      final lote =
          cosecha.lote.trim().isEmpty
              ? 'Sin lote registrado'
              : cosecha.lote.trim();
      lotes.update(
        lote,
        (k) => k + cosecha.kilos,
        ifAbsent: () => cosecha.kilos,
      );
      final nombre = cosecha.trabajador.trim();
      if (nombre.isNotEmpty) {
        final id =
            cosecha.trabajadorId.isEmpty
                ? 'nombre:${normalizarBusqueda(nombre)}'
                : 'id:${cosecha.trabajadorId}';
        trabajadores[id] = (
          nombre: nombre,
          kilos: (trabajadores[id]?.kilos ?? 0) + cosecha.kilos,
        );
      }
    }
    for (final venta in datos.ventas) {
      final dia = _dia(venta.fecha);
      if (dia == null || !incluye(dia)) continue;
      final monto = (_positivo(venta.totalPagar) * 100).round();
      grupos[clave(dia)]!.ingresos += monto;
      latas += _positivo(venta.totalLatas);
      ventas++;
      var desglosado = 0;
      for (final item in venta.items) {
        final subtotal = (_positivo(item.subtotal) * 100).round();
        desglosado += subtotal;
        final tipo =
            item.tipoCafe.isEmpty ? 'Tipo sin registrar' : item.tipoCafe;
        final estado = item.estadoCafe;
        final etiqueta = estado == null ? tipo : '$tipo · ${estado.etiqueta}';
        porTipoVenta.update(
          etiqueta,
          (valor) => valor + subtotal,
          ifAbsent: () => subtotal,
        );
      }
      if (monto > desglosado) {
        porTipoVenta.update(
          'Ventas sin desglose',
          (valor) => valor + monto - desglosado,
          ifAbsent: () => monto - desglosado,
        );
      }
    }
    for (final gasto in datos.gastos) {
      if (!incluye(gasto.fecha)) continue;
      grupos[clave(gasto.fecha)]!.costos += gasto.centavos;
      porCategoria.update(
        gasto.categoria,
        (total) => total + gasto.centavos,
        ifAbsent: () => gasto.centavos,
      );
    }
    serie = List.unmodifiable(grupos.values);
    porLote =
        lotes.entries.map((e) => (nombre: e.key, kilos: e.value)).toList()
          ..sort((a, b) => b.kilos.compareTo(a.kilos));
    porTrabajador =
        trabajadores.values.toList()
          ..sort((a, b) => b.kilos.compareTo(a.kilos));
  }

  late final EscalaFinca escala;
  late final List<PuntoFinca> serie;
  late final List<({String nombre, double kilos})> porLote;
  late final List<({String nombre, double kilos})> porTrabajador;
  final porCategoria = <CategoriaGasto, int>{};
  final porTipoVenta = <String, int>{};
  final int incompletos;
  double kilos = 0;
  double kilosSinFecha = 0;
  double latas = 0;
  int ventas = 0;
  int get ingresos => serie.fold(0, (suma, punto) => suma + punto.ingresos);
  int get costos => serie.fold(0, (suma, punto) => suma + punto.costos);
  int get resultado => ingresos - costos;
  double? get margen => ingresos == 0 ? null : resultado / ingresos * 100;
}
