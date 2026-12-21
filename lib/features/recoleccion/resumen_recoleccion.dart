import '../Calendario de actividades/tarea.dart' show diaCivil;
import '../liquidacion/liquidacion.dart'
    show compararFechas, normalizarBusqueda;
import 'cosecha_model.dart';

class RecoleccionPendienteTrabajador {
  RecoleccionPendienteTrabajador(this.id, this.registros)
    : nombre = registros
          .map((registro) => registro.trabajadorNombre.trim())
          .firstWhere((nombre) => nombre.isNotEmpty, orElse: () => ''),
      kilos = registros.fold(
        0.0,
        (total, registro) => total + (pesoPendiente(registro) ?? 0),
      );

  final String id;
  final String nombre;
  final List<CosechaModel> registros;
  final double kilos;
}

double? pesoPendiente(CosechaModel cosecha) =>
    cosecha.kilos.isFinite && cosecha.kilos > 0 ? cosecha.kilos : null;

String claveTrabajadorCosecha(CosechaModel cosecha) {
  if (cosecha.trabajadorId.isNotEmpty) return 'id:${cosecha.trabajadorId}';
  final nombre = normalizarBusqueda(cosecha.trabajadorNombre);
  return nombre.isEmpty && cosecha.id != null
      ? 'sin-trabajador:${cosecha.id}'
      : 'nombre:${cosecha.fincaId}:$nombre';
}

List<RecoleccionPendienteTrabajador> agruparRecoleccionPendiente(
  Iterable<CosechaModel> cosechas,
) {
  final porTrabajador = <String, List<CosechaModel>>{};
  for (final cosecha in cosechas) {
    (porTrabajador[claveTrabajadorCosecha(cosecha)] ??= []).add(cosecha);
  }
  return [
    for (final grupo in porTrabajador.entries)
      RecoleccionPendienteTrabajador(
        grupo.key,
        grupo.value..sort((a, b) => compararFechas(a.fecha, b.fecha)),
      ),
  ]..sort((a, b) {
    final nombre = normalizarBusqueda(
      a.nombre,
    ).compareTo(normalizarBusqueda(b.nombre));
    return nombre != 0 ? nombre : a.id.compareTo(b.id);
  });
}

DateTime lunesRecoleccion(DateTime fecha) =>
    diaCivil(fecha).subtract(Duration(days: fecha.weekday - DateTime.monday));
