import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

typedef CodigoRecuperacion = ({String id, Duration vigencia, Duration reenvio});

class ErrorRecuperacion implements Exception {
  const ErrorRecuperacion(this.codigo, {this.espera = Duration.zero});

  final String codigo;
  final Duration espera;
}

class RecuperacionService {
  const RecuperacionService();

  Future<CodigoRecuperacion> enviar(String correo) async {
    final datos = await _solicitar({'accion': 'enviar', 'correo': correo});
    final id = datos['id'];
    final vigencia = datos['vigencia'];
    final reenvio = datos['reenvio'];
    if (id is! String || vigencia is! int || reenvio is! int) {
      throw const ErrorRecuperacion('no_disponible');
    }
    return (
      id: id,
      vigencia: Duration(milliseconds: vigencia),
      reenvio: Duration(milliseconds: reenvio),
    );
  }

  Future<String> verificar(String correo, String id, String codigo) async {
    final datos = await _solicitar({
      'accion': 'verificar',
      'correo': correo,
      'id': id,
      'codigo': codigo,
    });
    final autorizacion = datos['autorizacion'];
    if (autorizacion is! String || autorizacion.isEmpty) {
      throw const ErrorRecuperacion('no_disponible');
    }
    return autorizacion;
  }

  Future<void> actualizar(String autorizacion, String contrasena) =>
      FirebaseAuth.instance.confirmPasswordReset(
        code: autorizacion,
        newPassword: contrasena,
      );

  Future<void> enviarEnlace(String correo) =>
      FirebaseAuth.instance.sendPasswordResetEmail(email: correo);

  Future<Map<String, dynamic>> _solicitar(Map<String, String> datos) async {
    final proyecto = Firebase.app().options.projectId;
    final url = Uri.https(
      'us-central1-$proyecto.cloudfunctions.net',
      '/passwordRecovery',
    );
    try {
      final respuesta = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(datos),
          )
          .timeout(const Duration(seconds: 35));
      if (respuesta.statusCode == 404) {
        throw const ErrorRecuperacion('sin_servicio_codigo');
      }
      final contenido = jsonDecode(respuesta.body);
      if (contenido is! Map<String, dynamic>) {
        throw const ErrorRecuperacion('no_disponible');
      }
      if (respuesta.statusCode != 200) {
        final error = contenido['error'];
        final espera = contenido['esperar'];
        throw ErrorRecuperacion(
          error is String ? error : 'no_disponible',
          espera: Duration(milliseconds: espera is int ? espera : 0),
        );
      }
      return contenido;
    } on FormatException {
      throw const ErrorRecuperacion('no_disponible');
    } on TimeoutException {
      throw const ErrorRecuperacion('conexion');
    } on http.ClientException {
      throw const ErrorRecuperacion('conexion');
    }
  }
}
