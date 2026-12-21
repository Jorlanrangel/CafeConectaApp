import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import 'recuperacion_service.dart';

enum _Paso { correo, codigo, contrasena }

class RecuperacionScreen extends StatefulWidget {
  const RecuperacionScreen({
    super.key,
    this.correoInicial = '',
    this.servicio = const RecuperacionService(),
  });

  final String correoInicial;
  final RecuperacionService servicio;

  @override
  State<RecuperacionScreen> createState() => _RecuperacionScreenState();
}

class _RecuperacionScreenState extends State<RecuperacionScreen> {
  static final _correoValido = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  final _formulario = GlobalKey<FormState>();
  late final _correo = TextEditingController(text: widget.correoInicial);
  final _codigo = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();

  _Paso _paso = _Paso.correo;
  bool _ocupado = false;
  bool _ocultar = true;
  bool _enlaceDisponible = false;
  String? _error;
  String? _reto;
  String? _autorizacion;
  DateTime? _vence;
  DateTime? _reenviarDesde;
  Timer? _reloj;

  String get _email => _correo.text.trim();

  int _segundosRestantes(DateTime? fecha) {
    final ms = fecha?.difference(DateTime.now()).inMilliseconds ?? 0;
    return ms > 0 ? (ms / 1000).ceil() : 0;
  }

  String _duracion(int segundos) =>
      '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';

  void _actualizarReloj() {
    _reloj ??= Timer.periodic(const Duration(milliseconds: 250), (_) {
      setState(() {});
      if (_segundosRestantes(_vence) == 0 &&
          _segundosRestantes(_reenviarDesde) == 0) {
        _detenerReloj();
      }
    });
  }

  void _detenerReloj() {
    _reloj?.cancel();
    _reloj = null;
  }

  @override
  void dispose() {
    _detenerReloj();
    _correo.dispose();
    _codigo.dispose();
    _contrasena.dispose();
    _confirmacion.dispose();
    super.dispose();
  }

  Future<void> _ejecutar(Future<void> Function() accion) async {
    if (_ocupado) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await accion();
    } on ErrorRecuperacion catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.espera > Duration.zero && error.codigo == 'limite') {
          _reenviarDesde = DateTime.now().add(error.espera);
          _actualizarReloj();
        }
        if (error.codigo == 'codigo_vencido' ||
            error.codigo == 'intentos_agotados') {
          _vence = null;
        }
        if (error.codigo == 'sin_servicio_codigo') _enlaceDisponible = true;
        _error = switch (error.codigo) {
          'codigo_invalido' =>
            'El código es incorrecto. Revísalo e intenta de nuevo.',
          'codigo_vencido' => 'El código venció. Solicita uno nuevo.',
          'intentos_agotados' =>
            'Agotaste los intentos. Solicita un código nuevo.',
          'limite' =>
            'Has solicitado varios códigos. Espera antes de volver a intentarlo.',
          'conexion' => 'Comprueba tu conexión a internet e intenta de nuevo.',
          'correo_invalido' =>
            'Revisa que el correo esté escrito correctamente.',
          'sin_servicio_codigo' =>
            'Puedes recuperar la contraseña con un enlace por correo.',
          _ => 'No pudimos completar la solicitud. Intenta de nuevo.',
        };
      });
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        final codigo = error.code;
        if (codigo == 'invalid-action-code' ||
            codigo == 'expired-action-code') {
          _paso = _Paso.codigo;
          _autorizacion = null;
          _vence = null;
          _contrasena.clear();
          _confirmacion.clear();
        }
        _error = switch (codigo) {
          'weak-password' || 'password-does-not-meet-requirements' =>
            'Usa una contraseña más segura. Combina letras, números y símbolos.',
          'invalid-action-code' || 'expired-action-code' =>
            'La autorización ya no es válida. Solicita un código nuevo.',
          'network-request-failed' =>
            'Comprueba tu conexión a internet e intenta de nuevo.',
          'too-many-requests' => 'Demasiados intentos. Intenta más tarde.',
          _ => 'No pudimos completar la solicitud. Intenta de nuevo.',
        };
      });
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _enviarCodigo() => _ejecutar(() async {
    if (_segundosRestantes(_reenviarDesde) > 0) return;
    if (_paso == _Paso.correo && !_formulario.currentState!.validate()) return;
    final envio = await widget.servicio.enviar(_email);
    if (!mounted) return;
    final ahora = DateTime.now();
    setState(() {
      _reto = envio.id;
      _vence = ahora.add(envio.vigencia);
      _reenviarDesde = ahora.add(envio.reenvio);
      _enlaceDisponible = false;
      _codigo.clear();
      _paso = _Paso.codigo;
    });
    _actualizarReloj();
  });

  Future<void> _validarCodigo() => _ejecutar(() async {
    if (_segundosRestantes(_vence) == 0) return;
    if (!_formulario.currentState!.validate()) return;
    final autorizacion = await widget.servicio.verificar(
      _email,
      _reto!,
      _codigo.text,
    );
    if (!mounted) return;
    _detenerReloj();
    setState(() {
      _autorizacion = autorizacion;
      _codigo.clear();
      _paso = _Paso.contrasena;
    });
  });

  Future<void> _actualizar() => _ejecutar(() async {
    if (!_formulario.currentState!.validate()) return;
    await widget.servicio.actualizar(_autorizacion!, _contrasena.text.trim());
    if (!mounted) return;
    Navigator.of(
      context,
    ).pop('Contraseña actualizada. Ya puedes iniciar sesión.');
  });

  Future<void> _enviarEnlace() => _ejecutar(() async {
    if (!_formulario.currentState!.validate()) return;
    try {
      await widget.servicio.enviarEnlace(_email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
    if (!mounted) return;
    Navigator.of(context).pop(
      'Si hay una cuenta con ese correo, recibirás un enlace de recuperación.',
    );
  });

  void _cambiarCorreo() {
    _detenerReloj();
    setState(() {
      _paso = _Paso.correo;
      _codigo.clear();
      _vence = null;
      _reenviarDesde = null;
      _reto = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final (titulo, descripcion, icono) = switch (_paso) {
      _Paso.correo => (
        'Restablecer contraseña',
        'Escribe el correo de tu cuenta para recibir un código de verificación.',
        Icons.mark_email_unread_outlined,
      ),
      _Paso.codigo => (
        'Verifica tu correo',
        'Si hay una cuenta con $_email, recibirás un código de 6 dígitos. Revisa también el correo no deseado.',
        Icons.pin_outlined,
      ),
      _Paso.contrasena => (
        'Confirma tu nueva contraseña',
        'Escribe la nueva contraseña y repítela para actualizarla.',
        Icons.lock_reset_outlined,
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recuperar acceso'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF20352A),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formulario,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFFE7F1E4),
                        foregroundColor: AppColors.primary,
                        child: Icon(icono, size: 28),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      titulo,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(descripcion),
                    const SizedBox(height: 24),
                    ...switch (_paso) {
                      _Paso.correo => _camposCorreo(),
                      _Paso.codigo => _camposCodigo(),
                      _Paso.contrasena => _camposContrasena(),
                    },
                    if (_ocupado) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    if (_error case final error?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _camposCorreo() {
    final espera = _segundosRestantes(_reenviarDesde);
    return [
      TextFormField(
        key: const ValueKey('correo'),
        controller: _correo,
        enabled: !_ocupado,
        decoration: const InputDecoration(
          labelText: 'Correo electrónico',
          prefixIcon: Icon(Icons.email_outlined),
        ),
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        autocorrect: false,
        onFieldSubmitted: espera == 0 ? (_) => _enviarCodigo() : null,
        validator:
            (valor) =>
                _email.length <= 254 && _correoValido.hasMatch(_email)
                    ? null
                    : 'Ingresa un correo válido.',
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _ocupado || espera > 0 ? null : _enviarCodigo,
        child: Text(
          espera == 0 ? 'Enviar código' : 'Espera ${_duracion(espera)}',
        ),
      ),
      if (_enlaceDisponible)
        TextButton(
          onPressed: _ocupado ? null : _enviarEnlace,
          child: const Text('Enviar enlace de recuperación'),
        ),
    ];
  }

  List<Widget> _camposCodigo() {
    final vigencia = _segundosRestantes(_vence);
    final espera = _segundosRestantes(_reenviarDesde);
    return [
      TextFormField(
        key: const ValueKey('codigo'),
        controller: _codigo,
        enabled: !_ocupado && vigencia > 0,
        decoration: const InputDecoration(
          labelText: 'Código de verificación',
          hintText: '6 dígitos',
        ),
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        onFieldSubmitted: (_) => _validarCodigo(),
        validator:
            (valor) =>
                valor?.length == 6 ? null : 'Escribe los 6 dígitos del código.',
      ),
      const SizedBox(height: 8),
      Text(
        vigencia > 0
            ? 'El código vence en ${_duracion(vigencia)}'
            : 'Solicita un nuevo código para continuar.',
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: !_ocupado && vigencia > 0 ? _validarCodigo : null,
        child: const Text('Verificar código'),
      ),
      OutlinedButton(
        onPressed: !_ocupado && espera == 0 ? _enviarCodigo : null,
        child: Text(
          espera == 0
              ? 'Solicitar un nuevo código'
              : 'Puedes reenviar en ${_duracion(espera)}',
        ),
      ),
      TextButton(
        onPressed: _ocupado ? null : _cambiarCorreo,
        child: const Text('Cambiar correo'),
      ),
    ];
  }

  List<Widget> _camposContrasena() => [
    TextFormField(
      key: const ValueKey('contrasena'),
      controller: _contrasena,
      enabled: !_ocupado,
      obscureText: _ocultar,
      autofillHints: const [AutofillHints.newPassword],
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: 'Nueva contraseña',
        helperText: 'Al menos 8 caracteres',
        suffixIcon: IconButton(
          tooltip: _ocultar ? 'Mostrar contraseñas' : 'Ocultar contraseñas',
          icon: Icon(
            _ocultar
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _ocultar = !_ocultar),
        ),
      ),
      validator:
          (valor) =>
              (valor ?? '').trim().length < 8
                  ? 'Usa al menos 8 caracteres.'
                  : null,
    ),
    const SizedBox(height: 12),
    TextFormField(
      key: const ValueKey('confirmacion'),
      controller: _confirmacion,
      enabled: !_ocupado,
      obscureText: _ocultar,
      decoration: const InputDecoration(labelText: 'Confirmar contraseña'),
      onFieldSubmitted: (_) => _actualizar(),
      validator:
          (valor) =>
              (valor ?? '').trim() == _contrasena.text.trim()
                  ? null
                  : 'Las contraseñas deben coincidir.',
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _ocupado ? null : _actualizar,
      child: const Text('Actualizar contraseña'),
    ),
  ];
}
