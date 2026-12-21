import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../core/cola_sincronizacion.dart';
import '../../fincas/finca_model.dart';
import '../recoleccion/trabajador_model.dart';
import 'deudas_trabajador.dart';
import 'liquidacion.dart';

class LiquidacionesService {
  LiquidacionesService._(String uid)
    : _db = FirebaseFirestore.instance,
      _usuario = FirebaseFirestore.instance.collection('usuarios').doc(uid);

  static LiquidacionesService? paraUsuarioActual() {
    final usuario = FirebaseAuth.instance.currentUser;
    return usuario == null ? null : LiquidacionesService._(usuario.uid);
  }

  static Future<Liquidacion> sincronizar(
    String uid,
    Liquidacion liquidacion, {
    required int revisionDeudas,
    required Set<String> recoleccionesLocales,
  }) => LiquidacionesService._(uid)._guardar(
    liquidacion,
    revisionDeudas: revisionDeudas,
    idOperacion: liquidacion.id,
    recoleccionesLocales: recoleccionesLocales,
  );

  // Deja margen dentro del máximo de escrituras de una transacción.
  static const maxRecolecciones = 450;

  final FirebaseFirestore _db;
  final DocumentReference<Map<String, dynamic>> _usuario;

  CollectionReference<Map<String, dynamic>> get _fincas =>
      _usuario.collection('fincas');

  CollectionReference<Map<String, dynamic>> get _trabajadores =>
      _usuario.collection('trabajadores');

  CollectionReference<Map<String, dynamic>> get _cosechas =>
      _usuario.collection('cosechas');

  CollectionReference<Map<String, dynamic>> get _liquidaciones =>
      _usuario.collection('liquidaciones');

  Stream<CuentaDeudas> deudas(String trabajadorId) => _trabajadores
      .doc(trabajadorId)
      .snapshots()
      .map((doc) => CuentaDeudas.deTrabajador(doc.data()));

  Future<void> registrarDeuda({
    required String fincaId,
    required String trabajadorId,
    required TipoDeuda tipo,
    required String concepto,
    required int montoCentavos,
  }) async {
    if (montoCentavos <= 0 ||
        concepto.length > 120 ||
        (tipo == TipoDeuda.productos && concepto.isEmpty)) {
      throw const ErrorLiquidacion(
        'Revisa el concepto y el valor de la deuda.',
      );
    }
    final destino = _trabajadores.doc(trabajadorId);
    final deuda = DeudaTrabajador(
      id: _trabajadores.doc().id,
      tipo: tipo,
      concepto: concepto,
      fecha: DateTime.now().toUtc(),
      montoCentavos: montoCentavos,
      saldoCentavos: montoCentavos,
    );
    await _db.runTransaction<void>((transaccion) async {
      final finca = await transaccion.get(_fincas.doc(fincaId));
      final trabajador = await transaccion.get(destino);
      if (!finca.exists || trabajador.data()?['fincaId'] != fincaId) {
        throw const ErrorLiquidacion(
          'La finca o el trabajador ya no está disponible.',
        );
      }
      final cuenta = CuentaDeudas.deTrabajador(trabajador.data());
      final actualizada = CuentaDeudas(cuenta.revision + 1, [
        ...cuenta.pendientes,
        deuda,
      ]);
      if (utf8.encode(jsonEncode(actualizada.toMap())).length > 150000) {
        throw const ErrorLiquidacion(
          'La cuenta alcanzó el límite de deudas pendientes. Liquida parte del saldo antes de agregar otra.',
        );
      }
      transaccion.update(destino, {campoCuentaDeudas: actualizada.toMap()});
    });
  }

  Stream<List<FincaModel>> fincas() => _fincas.snapshots().map((snapshot) {
    return [
      for (final doc in snapshot.docs) FincaModel.fromMap(doc.data(), doc.id),
    ]..sort(
      (a, b) =>
          normalizarBusqueda(a.nombre).compareTo(normalizarBusqueda(b.nombre)),
    );
  });

  Stream<List<TrabajadorModel>> trabajadores(String fincaId) => _trabajadores
      .where('fincaId', isEqualTo: fincaId)
      .snapshots()
      .map((snapshot) {
        return [
          for (final doc in snapshot.docs)
            TrabajadorModel.fromMap(doc.data(), doc.id),
        ]..sort(
          (a, b) => normalizarBusqueda(
            a.nombre,
          ).compareTo(normalizarBusqueda(b.nombre)),
        );
      });

  Stream<Map<String, List<RecoleccionLiquidacion>>> cosechasPendientes(
    String fincaId,
  ) => _cosechas.where('fincaId', isEqualTo: fincaId).snapshots().map((
    snapshot,
  ) {
    final porTrabajador = <String, List<RecoleccionLiquidacion>>{};
    for (final doc in snapshot.docs) {
      final datos = doc.data();
      final id = datos['trabajadorId'];
      if (id is String && id.isNotEmpty) {
        (porTrabajador[id] ??= []).add(
          RecoleccionLiquidacion.fromMap(datos, doc.id),
        );
      }
    }
    for (final registros in porTrabajador.values) {
      registros.sort(ordenarRecolecciones);
    }
    return porTrabajador;
  });

  Stream<List<Liquidacion>> historial({
    String? trabajadorId,
    String? fincaId,
  }) => (trabajadorId != null
          ? _liquidaciones.where('trabajadorId', isEqualTo: trabajadorId)
          : fincaId != null
          ? _liquidaciones.where('fincaId', isEqualTo: fincaId)
          : _liquidaciones)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            if (fincaId == null || doc.data()['fincaId'] == fincaId)
              Liquidacion.fromMap(doc.id, doc.data()),
        ]..sort((a, b) => compararFechas(a.fecha, b.fecha)),
      );

  Future<Liquidacion> guardar(
    Liquidacion liquidacion, {
    required int revisionDeudas,
  }) => _guardar(liquidacion, revisionDeudas: revisionDeudas);

  Future<Liquidacion> _guardar(
    Liquidacion liquidacion, {
    required int revisionDeudas,
    String? idOperacion,
    Set<String> recoleccionesLocales = const {},
  }) async {
    final recolecciones = liquidacion.recolecciones;
    final datos = liquidacion.toMap();
    if (recolecciones.isEmpty ||
        recolecciones.length > maxRecolecciones ||
        utf8.encode(jsonEncode(datos)).length > 700000) {
      throw const ErrorLiquidacion(
        'El desglose es demasiado grande. Reduce los registros antes de liquidar.',
      );
    }
    final kilos = recolecciones.fold<double>(
      0,
      (suma, cosecha) => suma + (cosecha.kilos ?? 0),
    );
    final precio = liquidacion.precio;
    final bruto = precio == null ? 0.0 : calcularPago(kilos, precio);
    if (!montoLiquidacionValido(bruto) ||
        kilos != liquidacion.kilos ||
        bruto != liquidacion.totalBruto ||
        recolecciones.any(
          (cosecha) => cosecha.id.isEmpty || !cosecha.liquidable,
        ) ||
        recolecciones.map((cosecha) => cosecha.id).toSet().length !=
            recolecciones.length) {
      throw const ErrorLiquidacion(
        'Revisa los registros, los kilos y el precio antes de liquidar.',
      );
    }
    final destino = _liquidaciones.doc(idOperacion);
    final origen = [
      for (final cosecha in recolecciones) _cosechas.doc(cosecha.id),
    ];
    return _db.runTransaction<Liquidacion>((transaccion) async {
      if (idOperacion != null) {
        final anterior = (await transaccion.get(destino)).data();
        if (anterior != null) return Liquidacion.fromMap(destino.id, anterior);
      }
      final finca = await transaccion.get(_fincas.doc(liquidacion.fincaId));
      final trabajador = await transaccion.get(
        _trabajadores.doc(liquidacion.trabajadorId),
      );
      if (!finca.exists ||
          trabajador.data()?['fincaId'] != liquidacion.fincaId ||
          finca.data()?['nombre'] != liquidacion.finca ||
          trabajador.data()?['nombre'] != liquidacion.trabajador) {
        throw const ErrorLiquidacion(
          'La finca o el trabajador cambió. Revisa la selección e intenta de nuevo.',
        );
      }
      final cuenta = CuentaDeudas.deTrabajador(trabajador.data());
      if (cuenta.revision != revisionDeudas) {
        throw const ErrorLiquidacion(
          'Las deudas cambiaron. Revisa los descuentos y confirma nuevamente.',
        );
      }
      final plan = cuenta.calcular((bruto * 100).round());
      if (liquidacion.total != plan.neto / 100 ||
          liquidacion.descontado != plan.descontado / 100 ||
          liquidacion.saldoDeuda != plan.cuenta.saldo / 100 ||
          jsonEncode(datos['descuentosDeuda']) !=
              jsonEncode(
                plan.descuentos.map((descuento) => descuento.toMap()).toList(),
              )) {
        throw const ErrorLiquidacion(
          'Revisa los descuentos y confirma nuevamente.',
        );
      }
      final registrosConfirmados = <Map<String, dynamic>>[];
      for (var i = 0; i < origen.length; i++) {
        final actual = await transaccion.get(origen[i]);
        final datosActuales = actual.data();
        const cambiaron = ErrorLiquidacion(
          'Las recolecciones cambiaron o ya se liquidaron. Revisa los kilos actuales.',
        );
        if (datosActuales == null ||
            datosActuales['trabajadorId'] != liquidacion.trabajadorId ||
            datosActuales['fincaId'] != liquidacion.fincaId) {
          throw cambiaron;
        }
        final confirmada =
            RecoleccionLiquidacion.fromMap(datosActuales, actual.id).toMap();
        registrosConfirmados.add(confirmada);
        final propuesta = recolecciones[i].toMap();
        if (recoleccionesLocales.contains(actual.id) &&
            propuesta['registradaEn'] == null) {
          propuesta['registradaEn'] = confirmada['registradaEn'];
          if (propuesta['registradaEn'] == null) {
            propuesta.remove('registradaEn');
          }
        }
        if (!mapEquals(propuesta, confirmada)) throw cambiaron;
      }

      final archivados = {...datos, 'recolecciones': registrosConfirmados};
      transaccion.set(destino, archivados);
      if (plan.descuentos.isNotEmpty) {
        transaccion.update(trabajador.reference, {
          campoCuentaDeudas: plan.cuenta.toMap(),
        });
      }
      for (final referencia in origen) {
        transaccion.delete(referencia);
      }
      return Liquidacion.fromMap(destino.id, archivados);
    }, timeout: const Duration(minutes: 2));
  }
}

class ErrorLiquidacion extends RechazoSincronizacion {
  const ErrorLiquidacion(super.mensaje);
}

String mensajeErrorLiquidacion(Object error, String accion) {
  if (error is ErrorLiquidacion) return error.mensaje;
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'Tu cuenta no tiene permiso para $accion.';
      case 'unauthenticated':
        return 'La sesión terminó. Inicia sesión de nuevo.';
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return 'No se pudo conectar. Revisa tu conexión e inténtalo de nuevo.';
      case 'aborted':
        return 'Hubo otro cambio al mismo tiempo. Revisa los datos e inténtalo de nuevo.';
    }
  }
  return 'No se pudo $accion. Inténtalo de nuevo.';
}
