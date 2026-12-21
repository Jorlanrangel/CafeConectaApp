import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const responsablePropio = 'yo-mismo';
final zonaBogota =
    (() {
      tz_data.initializeTimeZones();
      return tz.getLocation('America/Bogota');
    })();

DateTime diaCivil(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);
DateTime hoyBogota() => diaCivil(tz.TZDateTime.now(zonaBogota));

enum EstadoTarea {
  pendiente('Pendiente'),
  completada('Completada'),
  vencida('Vencida');

  const EstadoTarea(this.label);
  final String label;
}

class Tarea {
  const Tarea({
    this.id,
    required this.fincaId,
    required this.finca,
    required this.loteId,
    required this.lote,
    required this.responsables,
    required this.inicio,
    required this.fin,
    required this.titulo,
    required this.descripcion,
    required this.tipo,
    this.completada = false,
  });

  factory Tarea.fromMap(String id, Map<String, dynamic> data) => Tarea(
    id: id,
    fincaId: data['fincaId'] as String,
    finca: data['finca'] as String,
    loteId: data['loteId'] as String,
    lote: data['lote'] as String,
    responsables: Map<String, String>.from(data['responsables'] as Map),
    inicio: diaCivil(DateTime.parse(data['inicio'] as String)),
    fin: diaCivil(DateTime.parse(data['fin'] as String)),
    titulo: data['titulo'] as String,
    descripcion: data['descripcion'] as String? ?? '',
    tipo: data['tipo'] as String? ?? '',
    completada: data['completada'] == true,
  );

  final String? id;
  final String fincaId;
  final String finca;
  final String loteId;
  final String lote;
  final Map<String, String> responsables;
  final DateTime inicio;
  final DateTime fin;
  final String titulo;
  final String descripcion;
  final String tipo;
  final bool completada;

  tz.TZDateTime get fechaRecordatorio =>
      tz.TZDateTime(zonaBogota, fin.year, fin.month, fin.day - 1, 8);

  bool incluye(DateTime day) {
    final date = diaCivil(day);
    return !date.isBefore(inicio) && !date.isAfter(fin);
  }

  EstadoTarea estadoEn(DateTime hoy) {
    if (completada) return EstadoTarea.completada;
    return fin.isBefore(hoy) ? EstadoTarea.vencida : EstadoTarea.pendiente;
  }

  Map<String, dynamic> toMap() => {
    'fincaId': fincaId,
    'finca': finca,
    'loteId': loteId,
    'lote': lote,
    'responsables': responsables,
    'inicio': inicio.toIso8601String(),
    'fin': fin.toIso8601String(),
    'titulo': titulo,
    'descripcion': descripcion,
    'tipo': tipo,
    'completada': completada,
  };
}
