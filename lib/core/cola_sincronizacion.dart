import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class RechazoSincronizacion implements Exception {
  const RechazoSincronizacion(this.mensaje);

  final String mensaje;
}

/// Un archivo por operación, con el mismo ID hasta que el servidor la confirma.
class ColaSincronizacion<T> extends ChangeNotifier {
  ColaSincronizacion({
    required Future<Directory> directorio,
    required this.codificar,
    required this.decodificar,
    required this.enviar,
    this.antesDeEnviar,
    this.alConfirmar,
    this.alRechazar,
    this.validarAlta,
    this.intervalo = const Duration(seconds: 15),
  }) : _directorio = directorio;

  final Future<Directory> _directorio;
  final Map<String, dynamic> Function(T) codificar;
  final T Function(Map<String, dynamic>, String) decodificar;
  final Future<void> Function(String, T) enviar;
  final Future<bool> Function(bool restauradas)? antesDeEnviar;
  final Future<void> Function(String, T)? alConfirmar;
  final Future<void> Function(String, T, String)? alRechazar;
  final void Function(T, Iterable<T>)? validarAlta;
  final Duration intervalo;

  final _pendientes = <String, T>{};
  final _altas = <String, T>{};
  final _rechazadas = <String, String>{};
  final _descartando = <String>{};
  late final Future<void> _carga = _restaurar();
  Future<void>? _envio;
  Timer? _reintento;
  bool _cerrada = false;
  bool _errorLocal = false;
  bool _restauradas = false;
  bool _revisar = false;

  Iterable<T> get pendientes => _pendientes.values;
  String? rechazo(String id) => _rechazadas[id];
  bool get errorLocal => _errorLocal;
  Future<void> cargar() => _carga;

  void _notificar() {
    if (!_cerrada) notifyListeners();
  }

  File _archivo(Directory directorio, String id) =>
      File('${directorio.path}${Platform.pathSeparator}$id.json');

  File _archivoRechazo(Directory directorio, String id) =>
      File('${directorio.path}${Platform.pathSeparator}$id.rechazo');

  Future<void> _restaurar() async {
    final directorio = await _directorio;
    await directorio.create(recursive: true);
    await for (final archivo in directorio.list()) {
      if (archivo is! File || !archivo.path.endsWith('.json')) continue;
      try {
        final id = archivo.uri.pathSegments.last.split('.').first;
        final datos = jsonDecode(await archivo.readAsString());
        _pendientes[id] = decodificar(datos as Map<String, dynamic>, id);
        final rechazo = _archivoRechazo(directorio, id);
        if (await rechazo.exists()) {
          _rechazadas[id] = await rechazo.readAsString();
        }
      } on FormatException {
        _errorLocal = true;
      } on TypeError {
        _errorLocal = true;
      }
    }
    _restauradas = _pendientes.isNotEmpty;
    _notificar();
  }

  Future<void> guardar(String id, T operacion) async {
    await _carga;
    if (_pendientes.containsKey(id) || _altas.containsKey(id)) return;
    validarAlta?.call(operacion, [..._pendientes.values, ..._altas.values]);
    _altas[id] = operacion;
    try {
      final destino = _archivo(await _directorio, id);
      final datos = codificar(operacion);
      final restaurada = decodificar(datos, id);
      await _escribirArchivo(destino, jsonEncode(datos));
      _pendientes[id] = restaurada;
    } finally {
      _altas.remove(id);
    }
    _notificar();
    unawaited(sincronizar());
  }

  Future<void> descartarRechazada(String id) async {
    if (!_rechazadas.containsKey(id) || !_descartando.add(id)) return;
    try {
      final directorio = await _directorio;
      await _eliminarArchivo(_archivo(directorio, id));
      await _eliminarArchivo(_archivoRechazo(directorio, id));
      _pendientes.remove(id);
      _rechazadas.remove(id);
      _notificar();
    } finally {
      _descartando.remove(id);
    }
  }

  Future<void> _escribirArchivo(File destino, String contenido) async {
    final temporal = File('${destino.path}.tmp');
    await temporal.writeAsString(contenido, flush: true);
    await temporal.rename(destino.path);
  }

  Future<void> _eliminarArchivo(File archivo) async {
    try {
      await archivo.delete();
    } on FileSystemException {
      if (await archivo.exists()) rethrow;
    }
  }

  bool _enviable(String id) =>
      !_rechazadas.containsKey(id) && !_descartando.contains(id);

  Future<void> sincronizar({bool revisarRechazadas = false}) {
    if (_cerrada) return Future.value();
    if (revisarRechazadas) _revisar = true;
    _reintento?.cancel();
    return _envio ??= _procesar().whenComplete(() {
      _envio = null;
      if (!_cerrada && (_revisar || _pendientes.keys.any(_enviable))) {
        _reintento = Timer(intervalo, sincronizar);
      }
    });
  }

  Future<void> _procesar() async {
    try {
      await _carga;
      if (_cerrada) return;
      final directorio = await _directorio;
      if (_revisar) {
        _revisar = false;
        for (final id in _rechazadas.keys.toList()) {
          if (_descartando.contains(id)) continue;
          await _eliminarArchivo(_archivoRechazo(directorio, id));
          _rechazadas.remove(id);
        }
        _notificar();
      }
      if (_cerrada || !_pendientes.keys.any(_enviable)) return;
      final preparar = antesDeEnviar;
      if (preparar != null && !await preparar(_restauradas)) return;
      _restauradas = false;
      for (final entrada in _pendientes.entries.toList()) {
        final id = entrada.key;
        final operacion = entrada.value;
        if (_cerrada) break;
        if (!_enviable(id)) continue;
        try {
          await enviar(id, operacion);
        } on RechazoSincronizacion catch (error) {
          await _rechazar(id, operacion, error.mensaje);
          continue;
        } on FirebaseException catch (error) {
          if (error.code != 'permission-denied') break;
          await _rechazar(
            id,
            operacion,
            'El servidor rechazó el registro. Revisa los permisos de tu cuenta.',
          );
          continue;
        } on TimeoutException {
          break;
        }
        if (_cerrada) break;
        await alConfirmar?.call(id, operacion);
        await _eliminarArchivo(_archivo(directorio, id));
        _pendientes.remove(id);
        _notificar();
      }
    } on Exception {
      _errorLocal = true;
      _notificar();
    }
  }

  Future<void> _rechazar(String id, T operacion, String mensaje) async {
    await _escribirArchivo(_archivoRechazo(await _directorio, id), mensaje);
    _rechazadas[id] = mensaje;
    _notificar();
    if (!_cerrada) await alRechazar?.call(id, operacion, mensaje);
  }

  @override
  void dispose() {
    _cerrada = true;
    _reintento?.cancel();
    super.dispose();
  }
}
