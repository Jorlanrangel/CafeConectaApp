import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/cola_sincronizacion.dart';
import '../../core/formatos_colombia.dart';
import '../../core/notificaciones_locales.dart';
import '../liquidacion/liquidacion.dart';
import '../liquidacion/liquidaciones_service.dart';
import '../recoleccion/cola_cosechas.dart';
import '../recoleccion/cosecha_model.dart';
import '../ventas/ventas_model.dart';
import '../ventas/ventas_service.dart';

enum TipoOperacionFinca { venta, liquidacion }

sealed class OperacionFinca {
  const OperacionFinca(this.id);

  final String id;
  TipoOperacionFinca get tipo;
  String get descripcion;
  Map<String, dynamic> toMap();

  static OperacionFinca fromMap(Map<String, dynamic> datos, String id) {
    final registro = datos['registro'] as Map<String, dynamic>;
    return switch (datos['tipo']) {
      'venta' => VentaPendiente(id, VentaModel.fromMap(registro, id)),
      'liquidacion' => LiquidacionPendiente(
        id,
        Liquidacion.fromMap(id, registro),
        datos['revisionDeudas'] as int,
        Set<String>.from(datos['recoleccionesLocales'] as List),
      ),
      _ => throw const FormatException('Tipo de operación desconocido'),
    };
  }
}

class VentaPendiente extends OperacionFinca {
  const VentaPendiente(super.id, this.venta);

  final VentaModel venta;
  @override
  TipoOperacionFinca get tipo => TipoOperacionFinca.venta;
  @override
  String get descripcion => '${venta.comprador} · ${venta.fincaNombre}';
  @override
  Map<String, dynamic> toMap() => {
    'tipo': tipo.name,
    'registro': venta.toMap(),
  };
}

class LiquidacionPendiente extends OperacionFinca {
  const LiquidacionPendiente(
    super.id,
    this.liquidacion,
    this.revisionDeudas,
    this.recoleccionesLocales,
  );

  final Liquidacion liquidacion;
  final int revisionDeudas;
  final Set<String> recoleccionesLocales;
  @override
  TipoOperacionFinca get tipo => TipoOperacionFinca.liquidacion;
  @override
  String get descripcion => '${liquidacion.trabajador} · ${liquidacion.finca}';
  @override
  Map<String, dynamic> toMap() => {
    'tipo': tipo.name,
    'registro': liquidacion.toMap(),
    'revisionDeudas': revisionDeudas,
    'recoleccionesLocales': recoleccionesLocales.toList(),
  };
}

void evitarLiquidacionDuplicada(
  OperacionFinca propuesta,
  Iterable<OperacionFinca> pendientes,
) {
  if (propuesta is LiquidacionPendiente &&
      pendientes.whereType<LiquidacionPendiente>().any(
        (otra) =>
            otra.liquidacion.trabajadorId == propuesta.liquidacion.trabajadorId,
      )) {
    throw const ErrorLiquidacion(
      'Este trabajador ya tiene una liquidación pendiente. Revisa su estado antes de crear otra.',
    );
  }
}

class OperacionesFinca {
  OperacionesFinca(
    this.uid,
    this.cosechas,
    this.avisoEnApp, {
    this.solicitarPermiso = NotificacionesLocales.solicitarPermiso,
    this.mostrarAviso = NotificacionesLocales.avisarSincronizacion,
  }) {
    cola = ColaSincronizacion<OperacionFinca>(
      directorio: getApplicationSupportDirectory().then(
        (base) => Directory.fromUri(
          base.uri.resolve('operaciones_finca/${Uri.encodeComponent(uid)}/'),
        ),
      ),
      codificar: (operacion) => operacion.toMap(),
      decodificar: OperacionFinca.fromMap,
      validarAlta: evitarLiquidacionDuplicada,
      antesDeEnviar: _comprobarConexion,
      enviar: _enviar,
      alConfirmar:
          (id, operacion) => _avisar(
            id,
            operacion is VentaPendiente
                ? 'Venta sincronizada'
                : 'Liquidación confirmada',
            operacion.descripcion,
          ),
      alRechazar:
          (id, operacion, motivo) => _avisar(
            id,
            operacion is VentaPendiente
                ? 'Venta por revisar'
                : 'Liquidación por revisar',
            '${operacion.descripcion}. $motivo',
          ),
    );
  }

  final String uid;
  final ColaCosechas? cosechas;
  final void Function(String titulo, String mensaje) avisoEnApp;
  final Future<bool> Function() solicitarPermiso;
  final Future<bool> Function(String id, String titulo, String mensaje)
  mostrarAviso;
  late final ColaSincronizacion<OperacionFinca> cola;
  Future<void>? _permiso;
  bool _esperandoConexion = false;
  bool _cerrada = false;
  int _reconexiones = 0;

  DocumentReference<Map<String, dynamic>> get _cuenta =>
      FirebaseFirestore.instance.collection('usuarios').doc(uid);

  Future<void> guardarVenta(VentaModel venta) async {
    final id = _cuenta.collection('ventas').doc().id;
    await cola.guardar(id, VentaPendiente(id, venta));
    solicitarAvisos();
  }

  Future<void> guardarLiquidacion(
    Liquidacion liquidacion,
    int revisionDeudas,
    Set<String> recoleccionesLocales,
  ) async {
    final id = _cuenta.collection('liquidaciones').doc().id;
    await cola.guardar(
      id,
      LiquidacionPendiente(
        id,
        liquidacion,
        revisionDeudas,
        recoleccionesLocales,
      ),
    );
    solicitarAvisos();
  }

  void solicitarAvisos() => unawaited(_permiso ??= _pedirPermiso());

  Future<void> avisarCosechaConfirmada(
    String id,
    CosechaModel cosecha,
  ) => _avisar(
    'cosecha/$id',
    'Kilos registrados',
    'Los ${formatoNumero(cosecha.kilos)} kg de ${cosecha.trabajadorNombre} ya se reflejan en la aplicación.',
  );

  Future<void> _pedirPermiso() async {
    try {
      await solicitarPermiso();
    } catch (_) {
      // Los avisos en pantalla siguen disponibles.
    }
  }

  Future<bool> _comprobarConexion(bool restauradas) async {
    if (_cerrada || FirebaseAuth.instance.currentUser?.uid != uid) return false;
    try {
      await _cuenta
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
    } on TimeoutException {
      _esperandoConexion = true;
      return false;
    } on FirebaseException catch (error) {
      if (_esDesconexion(error)) {
        _esperandoConexion = true;
        return false;
      }
      if (error.code != 'permission-denied') return false;
      // Tras una respuesta del servidor, cada operación revisa sus permisos.
    }
    if (_cerrada) return false;
    if (_esperandoConexion || restauradas) {
      _esperandoConexion = false;
      await _avisar(
        'conexion-${_reconexiones++}',
        'Conexión disponible',
        'Se están enviando las ventas y liquidaciones pendientes.',
      );
    }
    return true;
  }

  bool _esDesconexion(FirebaseException error) => const {
    'unavailable',
    'deadline-exceeded',
    'network-request-failed',
  }.contains(error.code);

  Future<void> _enviar(String id, OperacionFinca operacion) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unauthenticated',
      );
    }
    try {
      switch (operacion) {
        case VentaPendiente():
          await VentaService.sincronizarVenta(uid, id, operacion.venta);
        case LiquidacionPendiente():
          final origen = cosechas;
          if (origen != null && operacion.recoleccionesLocales.isNotEmpty) {
            await origen.sincronizar();
            for (final cosecha in origen.pendientes) {
              if (!operacion.recoleccionesLocales.contains(cosecha.id)) {
                continue;
              }
              if (origen.rechazo(cosecha.id!) != null) {
                throw const ErrorLiquidacion(
                  'Una de las recolecciones incluidas fue rechazada. Revísala antes de liquidar.',
                );
              }
              throw TimeoutException(
                'La recolección todavía está pendiente de sincronizar.',
              );
            }
          }
          await LiquidacionesService.sincronizar(
            uid,
            operacion.liquidacion,
            revisionDeudas: operacion.revisionDeudas,
            recoleccionesLocales: operacion.recoleccionesLocales,
          );
      }
    } on FirebaseException catch (error) {
      if (_esDesconexion(error)) _esperandoConexion = true;
      rethrow;
    }
  }

  Future<void> _avisar(String id, String titulo, String mensaje) async {
    if (_cerrada || FirebaseAuth.instance.currentUser?.uid != uid) return;
    try {
      if (await mostrarAviso('$uid/$id', titulo, mensaje)) return;
    } catch (_) {
      // Una falla de notificación no altera el resultado de la transacción.
    }
    if (!_cerrada) avisoEnApp(titulo, mensaje);
  }

  void dispose() {
    _cerrada = true;
    cola.dispose();
  }
}
