import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificacionesLocales {
  static final plugin = FlutterLocalNotificationsPlugin();
  static Future<void>? _inicio;

  static bool get disponible =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> preparar() async {
    try {
      await (_inicio ??= _inicializar());
    } catch (_) {
      _inicio = null;
      rethrow;
    }
  }

  static Future<void> _inicializar() async {
    await plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notificacion'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

  static IOSFlutterLocalNotificationsPlugin? get _ios =>
      plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

  static Future<bool> solicitarPermiso() async {
    if (!disponible) return false;
    await preparar();
    return (await (_android?.requestNotificationsPermission() ??
            _ios?.requestPermissions(alert: true, sound: true))) ??
        false;
  }

  static int id(String clave) {
    var resultado = 0;
    for (final unidad in clave.codeUnits) {
      resultado = (31 * resultado + unidad) & 0x7fffffff;
    }
    return resultado;
  }

  static Future<bool> avisarSincronizacion(
    String clave,
    String titulo,
    String mensaje,
  ) async {
    if (!disponible) return false;
    await preparar();
    final android = _android;
    final permiso =
        android != null
            ? await android.areNotificationsEnabled()
            : (await _ios?.checkPermissions())?.isEnabled;
    if (permiso != true) return false;
    await plugin.show(
      id('sincronizacion/$clave'),
      titulo,
      mensaje,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'sincronizacion_finca',
          'Sincronización de la finca',
          channelDescription: 'Conexión y confirmación de registros guardados',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
    return true;
  }
}
