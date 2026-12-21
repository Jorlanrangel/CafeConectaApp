import '../liquidacion/liquidacion.dart';
import '../recoleccion/cosecha_model.dart';

double calcularKilosRecolectados({
  required Iterable<CosechaModel> pendientes,
  required Iterable<Liquidacion> liquidaciones,
  DateTime? corte,
}) {
  bool incluye(DateTime? fecha) =>
      corte == null || (fecha != null && fecha.isAfter(corte));
  double peso(double? kilos) =>
      kilos != null && kilos.isFinite && kilos > 0 ? kilos : 0;

  final archivadas = <String>{};
  var total = 0.0;
  for (final liquidacion in liquidaciones) {
    var kilosDesglosados = 0.0;
    for (final registro in liquidacion.recolecciones) {
      final kilos = peso(registro.kilos);
      kilosDesglosados += kilos;
      if (registro.id.isNotEmpty && !archivadas.add(registro.id)) continue;
      if (incluye(registro.registradaEn ?? registro.fecha)) total += kilos;
    }
    if (corte == null) {
      final sinDesglose = peso(liquidacion.kilos) - kilosDesglosados;
      if (sinDesglose > 0) total += sinDesglose;
    }
  }
  for (final cosecha in pendientes) {
    if (!archivadas.contains(cosecha.id) &&
        incluye(cosecha.registradaEn ?? cosecha.fecha)) {
      total += peso(cosecha.kilos);
    }
  }
  return total;
}
