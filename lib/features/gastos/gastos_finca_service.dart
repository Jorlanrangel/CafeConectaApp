import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../Calendario de actividades/tarea.dart' show hoyBogota;
import 'gasto_finca.dart';

class GastosFincaService {
  GastosFincaService._(String uid)
    : _db = FirebaseFirestore.instance,
      _usuario = FirebaseFirestore.instance.collection('usuarios').doc(uid);

  static GastosFincaService? paraUsuarioActual() {
    final usuario = FirebaseAuth.instance.currentUser;
    return usuario == null ? null : GastosFincaService._(usuario.uid);
  }

  final FirebaseFirestore _db;
  final DocumentReference<Map<String, dynamic>> _usuario;

  CollectionReference<Map<String, dynamic>> get _gastos =>
      _usuario.collection('gastosFinca');

  Stream<({List<GastoFinca> gastos, int incompletos})> observar(
    String fincaId,
  ) => _gastos.where('fincaId', isEqualTo: fincaId).snapshots().map((snapshot) {
    final gastos =
        snapshot.docs
            .map((doc) => GastoFinca.desdeDatos(doc.data()))
            .whereType<GastoFinca>()
            .toList();
    return (gastos: gastos, incompletos: snapshot.docs.length - gastos.length);
  });

  Future<void> guardar(String fincaId, GastoFinca gasto) async {
    if (gasto.concepto.trim().isEmpty ||
        gasto.concepto.length > 120 ||
        gasto.centavos <= 0 ||
        gasto.fecha.isAfter(hoyBogota()) ||
        gasto.liquidacionId != null) {
      throw const ErrorGasto(
        'Revisa el concepto, el valor y la fecha del gasto.',
      );
    }
    final finca = _usuario.collection('fincas').doc(fincaId);
    final destino = _gastos.doc();
    await _db.runTransaction<void>((transaccion) async {
      if (!(await transaccion.get(finca)).exists) {
        throw const ErrorGasto('La finca ya no está disponible.');
      }
      transaccion.set(destino, {
        ...gasto.toMap(),
        'fincaId': fincaId,
        'registradoEn': FieldValue.serverTimestamp(),
      });
    });
  }
}

class ErrorGasto implements Exception {
  const ErrorGasto(this.mensaje);
  final String mensaje;
}
