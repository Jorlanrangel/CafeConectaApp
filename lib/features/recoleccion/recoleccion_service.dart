import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../fincas/finca_model.dart';
import '../../fincas/finca_service.dart';
import '../../fincas/lote_model.dart';
import '../../fincas/lote_service.dart';
import '../liquidacion/deudas_trabajador.dart';
import 'cola_cosechas.dart';
import 'cosecha_model.dart';
import 'trabajador_model.dart';

class PendientesTrabajador {
  PendientesTrabajador({
    required this.trabajadorId,
    required this.revision,
    required Map<String, double?> pesos,
  }) : pesos = Map.unmodifiable(pesos);

  final String trabajadorId;
  final int revision;
  final Map<String, double?> pesos;

  double get kilos =>
      pesos.values.fold(0.0, (suma, peso) => suma + (peso ?? 0));
  int get registros => pesos.length;
  bool get hayPesosDesconocidos => pesos.values.contains(null);
}

class ErrorRecoleccion implements Exception {
  const ErrorRecoleccion(this.mensaje);

  final String mensaje;
}

class RecoleccionService {
  const RecoleccionService({this.cola, this.alGuardarLocal});

  final ColaCosechas? cola;
  final VoidCallback? alGuardarLocal;

  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;
  static const _revisionCosechas = 'revisionCosechas';
  static const _campoRecibo = 'reciboSincronizacion';

  static RecoleccionService paraSesion(
    String uid, {
    Future<void> Function(String, CosechaModel)? alConfirmar,
    VoidCallback? alGuardarLocal,
  }) {
    if (kIsWeb) return const RecoleccionService();
    return RecoleccionService(
      cola: ColaCosechas(
        directorio: getApplicationSupportDirectory().then(
          (base) => Directory.fromUri(
            base.uri.resolve('recolecciones/${Uri.encodeComponent(uid)}/'),
          ),
        ),
        enviar: (cosecha) => _confirmarCosecha(uid, cosecha.id!, cosecha),
        alConfirmar: alConfirmar,
      ),
      alGuardarLocal: alGuardarLocal,
    );
  }

  static CollectionReference<Map<String, dynamic>> _trabajadoresCol() =>
      _db.collection('usuarios').doc(_uid).collection('trabajadores');

  static CollectionReference<Map<String, dynamic>> _cosechasCol() =>
      _db.collection('usuarios').doc(_uid).collection('cosechas');

  Stream<List<FincaModel>> obtenerFincas() => FincaService.obtenerFincas();

  Stream<List<LoteModel>> obtenerLotes(String fincaId) =>
      LoteService.obtenerLotes(fincaId);

  Future<TrabajadorModel> guardarTrabajador(TrabajadorModel trabajador) async {
    final datos = trabajador.toMap();
    final doc = await _trabajadoresCol().add(datos);
    return TrabajadorModel.fromMap(datos, doc.id);
  }

  static Stream<List<TrabajadorModel>> obtenerTrabajadores() =>
      _trabajadoresCol()
          .orderBy('nombre')
          .snapshots()
          .map(
            (snap) => [
              for (final doc in snap.docs)
                TrabajadorModel.fromMap(doc.data(), doc.id),
            ],
          );

  Stream<List<TrabajadorModel>> obtenerTrabajadoresPorFinca(String fincaId) =>
      _trabajadoresCol()
          .where('fincaId', isEqualTo: fincaId)
          .snapshots()
          .map(
            (snap) => [
              for (final doc in snap.docs)
                TrabajadorModel.fromMap(doc.data(), doc.id),
            ]..sort(
              (a, b) =>
                  a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
            ),
          );

  Future<PendientesTrabajador> consultarPendientes(String trabajadorId) async {
    const servidor = GetOptions(source: Source.server);
    final coleccionCosechas = _cosechasCol();
    final trabajador = await _trabajadoresCol().doc(trabajadorId).get(servidor);
    final datos = trabajador.data();
    if (datos == null) {
      throw const ErrorRecoleccion('El trabajador ya no está disponible.');
    }
    final cosechas = await coleccionCosechas
        .where('trabajadorId', isEqualTo: trabajadorId)
        .get(servidor);
    return PendientesTrabajador(
      trabajadorId: trabajadorId,
      revision: _revision(datos),
      pesos: {
        for (final cosecha in cosechas.docs)
          cosecha.id: _peso(cosecha.data()['kilos']),
      },
    );
  }

  Future<void> eliminarTrabajador(PendientesTrabajador revisado) async {
    const cambiaron = ErrorRecoleccion(
      'Los registros pendientes cambiaron. Revisa los kilos y vuelve a confirmar.',
    );
    final trabajador = _trabajadoresCol().doc(revisado.trabajadorId);
    final cosechas = _cosechasCol();
    final actual = await consultarPendientes(revisado.trabajadorId);
    if (actual.revision != revisado.revision ||
        !mapEquals(actual.pesos, revisado.pesos)) {
      throw cambiaron;
    }
    // Firestore permite 500 escrituras por transacción, incluida la del trabajador.
    if (revisado.registros > 499) {
      throw const ErrorRecoleccion(
        'Hay demasiadas recolecciones para eliminar en una sola operación. Liquida los kilos pendientes antes de retirar al trabajador.',
      );
    }
    await _db.runTransaction<void>((transaccion) async {
      final datos = (await transaccion.get(trabajador)).data();
      if (datos == null || _revision(datos) != revisado.revision) {
        throw cambiaron;
      }
      if (CuentaDeudas.deTrabajador(datos).saldo > 0) {
        throw const ErrorRecoleccion(
          'Este trabajador tiene deudas pendientes. Liquida su saldo antes de eliminarlo.',
        );
      }

      for (final revisada in revisado.pesos.entries) {
        final cosecha = await transaccion.get(cosechas.doc(revisada.key));
        final datos = cosecha.data();
        if (datos == null ||
            datos['trabajadorId'] != revisado.trabajadorId ||
            _peso(datos['kilos']) != revisada.value) {
          throw cambiaron;
        }
      }

      transaccion.delete(trabajador);
      for (final id in revisado.pesos.keys) {
        transaccion.delete(cosechas.doc(id));
      }
    }, timeout: const Duration(minutes: 2));
  }

  static int _revision(Map<String, dynamic> datos) {
    final revision = datos[_revisionCosechas];
    return revision is int ? revision : 0;
  }

  static double? _peso(Object? valor) {
    final peso = switch (valor) {
      num numero => numero.toDouble(),
      String texto => double.tryParse(texto.trim().replaceAll(',', '.')),
      _ => null,
    };
    return peso != null && peso.isFinite && peso >= 0 ? peso : null;
  }

  static Stream<List<CosechaModel>> obtenerCosechasPorFinca(String fincaId) =>
      _observarCosechas(_cosechasCol().where('fincaId', isEqualTo: fincaId));

  Future<void> guardarCosecha(CosechaModel cosecha) async {
    final id = _cosechasCol().doc().id;
    final local = cola;
    if (local != null) {
      await local.guardar(id, cosecha);
      alGuardarLocal?.call();
      return;
    }
    try {
      await _confirmarCosecha(_uid, id, cosecha);
    } on CosechaRechazada catch (error) {
      throw ErrorRecoleccion(error.mensaje);
    }
  }

  static Future<void> _confirmarCosecha(
    String uid,
    String id,
    CosechaModel cosecha,
  ) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unauthenticated',
      );
    }
    final cuenta = _db.collection('usuarios').doc(uid);
    final trabajador = cuenta
        .collection('trabajadores')
        .doc(cosecha.trabajadorId);
    final finca = cuenta.collection('fincas').doc(cosecha.fincaId);
    final lote = finca.collection('lotes').doc(cosecha.loteId);
    final registros = cuenta.collection('cosechas');
    final registro = registros.doc(id);
    // El recibo permanece aunque la cosecha se liquide o se elimine.
    final recibo = registros.doc('recibo_$id');
    await _db.runTransaction<void>((transaccion) async {
      if ((await transaccion.get(recibo)).exists) return;
      final datos = (await transaccion.get(trabajador)).data();
      if (datos == null || datos['fincaId'] != cosecha.fincaId) {
        throw const CosechaRechazada(
          'El trabajador ya no está disponible en esta finca.',
        );
      }
      if (!(await transaccion.get(finca)).exists ||
          !(await transaccion.get(lote)).exists) {
        throw const CosechaRechazada(
          'La finca o el lote ya no está disponible.',
        );
      }
      // Un alta concurrente invalida cualquier revisión de borrado anterior.
      transaccion.update(trabajador, {_revisionCosechas: _revision(datos) + 1});
      transaccion.set(registro, {
        ...cosecha.toMap(),
        'registradaEn': FieldValue.serverTimestamp(),
      });
      transaccion.set(recibo, {_campoRecibo: true});
    }, timeout: const Duration(seconds: 10));
  }

  static Stream<List<CosechaModel>> obtenerCosechas() =>
      _observarCosechas(_cosechasCol());

  static Stream<List<CosechaModel>> _observarCosechas(
    Query<Map<String, dynamic>> consulta,
  ) => consulta.snapshots().map(
    (snap) => [
      for (final doc in snap.docs)
        if (doc.data()[_campoRecibo] != true)
          CosechaModel.fromMap(doc.data(), doc.id),
    ]..sort((a, b) {
      final fechaA = a.fecha;
      final fechaB = b.fecha;
      if (fechaA == null) return fechaB == null ? 0 : 1;
      return fechaB == null ? -1 : fechaB.compareTo(fechaA);
    }),
  );

  static Future<void> eliminarCosecha(String id) =>
      _cosechasCol().doc(id).delete();
}
