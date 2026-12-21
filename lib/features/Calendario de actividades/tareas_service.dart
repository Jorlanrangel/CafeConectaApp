import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/notificaciones_locales.dart';
import 'tarea.dart';

class TareasService {
  TareasService() : uid = FirebaseAuth.instance.currentUser!.uid;

  final String uid;

  DocumentReference<Map<String, dynamic>> get _usuario =>
      FirebaseFirestore.instance.collection('usuarios').doc(uid);

  CollectionReference<Map<String, dynamic>> get _tareas =>
      _usuario.collection('tareas');

  Stream<List<Tarea>> observar() => _tareas
      .orderBy('inicio')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs) Tarea.fromMap(doc.id, doc.data()),
        ],
      );

  Future<Map<String, String>> trabajadores(String fincaId) async {
    final result =
        await _usuario
            .collection('trabajadores')
            .where('fincaId', isEqualTo: fincaId)
            .get();
    return {
      for (final doc in result.docs)
        doc.id: doc.data()['nombre']?.toString() ?? 'Trabajador',
    };
  }

  Future<String> guardar(Tarea tarea) async {
    final ref = _tareas.doc(tarea.id);
    if (tarea.id == null) {
      await ref.set(tarea.toMap());
    } else {
      final data = tarea.toMap()..remove('completada');
      await ref.update(data);
    }
    return ref.id;
  }

  Future<void> cambiarEstado(String id, bool completada) =>
      _tareas.doc(id).update({'completada': completada});

  Future<void> eliminar(String id) => _tareas.doc(id).delete();
}

class RecordatoriosTareas {
  static final _plugin = NotificacionesLocales.plugin;
  static bool get disponible => NotificacionesLocales.disponible;
  static int _id(String uid, String id) => NotificacionesLocales.id('$uid/$id');

  static Future<void> cancelar(String uid, String id) async {
    if (!disponible) return;
    await NotificacionesLocales.preparar();
    await _plugin.cancel(_id(uid, id));
  }

  static Future<bool> actualizar(
    String uid,
    String id,
    Tarea tarea, {
    bool? completada,
  }) async {
    if (!disponible) return true;
    await cancelar(uid, id);
    if (completada ?? tarea.completada) return true;

    final fecha = tarea.fechaRecordatorio;
    if (!fecha.isAfter(tz.TZDateTime.now(zonaBogota))) return true;

    if (!await NotificacionesLocales.solicitarPermiso()) return false;

    await _plugin.zonedSchedule(
      _id(uid, id),
      'Tarea por vencer mañana',
      '${tarea.titulo} · ${tarea.finca} · ${tarea.lote}',
      fecha,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'tareas_finca',
          'Tareas de la finca',
          channelDescription: 'Recordatorios de tareas próximas a vencer',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'tarea:$uid/$id',
    );
    return true;
  }
}
