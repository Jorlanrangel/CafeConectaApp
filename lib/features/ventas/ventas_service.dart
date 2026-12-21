import 'package:cafeconecta_aplication/features/ventas/ventas_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/cola_sincronizacion.dart';

class VentaService {
  static final _db = FirebaseFirestore.instance;
  static String get _uid => FirebaseAuth.instance.currentUser!.uid;
  static const _recibo = 'reciboSincronizacion';

  static CollectionReference<Map<String, dynamic>> _col() =>
      _db.collection('usuarios').doc(_uid).collection('ventas');

  static Future<void> guardarVenta(VentaModel v) async {
    await _col().add(v.toMap());
  }

  static Future<void> sincronizarVenta(
    String uid,
    String id,
    VentaModel venta,
  ) {
    final usuario = _db.collection('usuarios').doc(uid);
    final ventas = usuario.collection('ventas');
    final recibo = ventas.doc('recibo_$id');
    final destino = ventas.doc(id);
    final finca = usuario.collection('fincas').doc(venta.fincaId);
    return _db.runTransaction<void>((transaccion) async {
      if ((await transaccion.get(recibo)).exists) return;
      if (!(await transaccion.get(finca)).exists) {
        throw const RechazoSincronizacion(
          'La finca de la venta ya no está disponible.',
        );
      }
      transaccion.set(destino, venta.toMap());
      transaccion.set(recibo, {_recibo: true});
    }, timeout: const Duration(seconds: 15));
  }

  static Stream<List<VentaModel>> obtenerVentas() => _observar(_col());

  static Stream<List<VentaModel>> obtenerVentasPorFinca(String fincaId) =>
      _observar(_col().where('fincaId', isEqualTo: fincaId));

  static Stream<List<VentaModel>> _observar(
    Query<Map<String, dynamic>> consulta,
  ) => consulta.snapshots().map((snapshot) {
    final ventas = [
      for (final doc in snapshot.docs)
        if (doc.data()[_recibo] != true) VentaModel.fromMap(doc.data(), doc.id),
    ];
    ventas.sort((a, b) {
      final fechaA = a.fecha;
      final fechaB = b.fecha;
      if (fechaA == null) return fechaB == null ? 0 : 1;
      return fechaB == null ? -1 : fechaB.compareTo(fechaA);
    });
    return ventas;
  });

  static Future<void> eliminarVenta(String id) async {
    await _col().doc(id).delete();
  }
}
