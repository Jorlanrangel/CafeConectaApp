import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../home/home_screen.dart';
import '../splash/estilo_bienvenida.dart';
import 'recuperacion_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.entrada = const AlwaysStoppedAnimation(1.0),
  });

  final Animation<double> entrada;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _formatoCorreo = RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$');
  static final _desplazamiento = Tween<Offset>(
    begin: const Offset(0, 0.15),
    end: Offset.zero,
  );

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Inicio de sesión exitoso!'),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } on FirebaseAuthException catch (e) {
      String mensaje;
      switch (e.code) {
        case 'network-request-failed':
          mensaje =
              'Conéctate a internet para iniciar sesión en este dispositivo.';
          break;
        case 'user-not-found':
          mensaje = 'No existe una cuenta con este correo';
          break;
        case 'wrong-password':
          mensaje = 'Contraseña incorrecta';
          break;
        case 'invalid-email':
          mensaje = 'El correo no es válido';
          break;
        case 'user-disabled':
          mensaje = 'Esta cuenta ha sido deshabilitada';
          break;
        case 'too-many-requests':
          mensaje = 'Demasiados intentos. Intenta más tarde';
          break;
        default:
          mensaje = 'Error al iniciar sesión. Intenta de nuevo';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(mensaje),
            backgroundColor: AppColors.secondary,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final mensaje = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder:
            (_) => RecuperacionScreen(correoInicial: _emailCtrl.text.trim()),
      ),
    );
    if (!mounted || mensaje == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: AppColors.primary),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light.copyWith(
      systemNavigationBarColor: Colors.white,
      systemNavigationBarDividerColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
    child: Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, viewport) {
          final pantalla = MediaQuery.sizeOf(context);
          final horizontal =
              pantalla.width > pantalla.height && viewport.maxWidth >= 680;
          if (horizontal) {
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Row(
                    children: [
                      const Expanded(
                        child: SizedBox.expand(child: _RetratoIngreso()),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: _panelFormulario(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final ancho = math.min(viewport.maxWidth, 520.0);
          final altoFoto = math.min(
            math.max(pantalla.height - 355, 175.0),
            math.min(ancho, pantalla.height * 0.51),
          );
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Center(
              child: SizedBox(
                width: ancho,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: altoFoto + 68,
                      child: const _RetratoIngreso(),
                    ),
                    Padding(
                      padding: EdgeInsets.only(top: altoFoto),
                      child: _panelFormulario(),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _panelFormulario() {
    final tema = Theme.of(context);
    return SlideTransition(
      position: _desplazamiento.animate(widget.entrada),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Theme(
            data: tema.copyWith(
              inputDecorationTheme: tema.inputDecorationTheme.copyWith(
                fillColor: Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: EstiloBienvenida.borde),
                ),
              ),
            ),
            child: _formulario(),
          ),
        ),
      ),
    );
  }

  Widget _formulario() {
    final formaBoton = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return AutofillGroup(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Bienvenido',
              style: EstiloBienvenida.titulo.copyWith(
                color: EstiloBienvenida.texto,
                fontSize: 36,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Inicia sesión para gestionar tu finca.',
              style: TextStyle(color: EstiloBienvenida.textoSecundario),
            ),
            const SizedBox(height: 14),
            _campo(
              'Correo electrónico',
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: const InputDecoration(
                  hintText: 'nombre@ejemplo.com',
                ),
                validator: (value) {
                  final correo = value?.trim() ?? '';
                  if (correo.isEmpty) {
                    return 'Ingresa tu correo electrónico';
                  }
                  if (!_formatoCorreo.hasMatch(correo)) {
                    return 'Ingresa un correo válido';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 10),
            _campo(
              'Contraseña',
              TextFormField(
                controller: _passCtrl,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _login(),
                decoration: InputDecoration(
                  hintText: 'Ingresa tu contraseña',
                  suffixIcon: IconButton(
                    tooltip:
                        _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: EstiloBienvenida.textoSecundario,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Ingresa tu contraseña';
                  }
                  if (value.length < 6) {
                    return 'Mínimo 6 caracteres';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loading ? null : _login,
              style: FilledButton.styleFrom(
                shape: formaBoton,
                minimumSize: const Size(0, 48),
                backgroundColor: EstiloBienvenida.verde,
                foregroundColor: EstiloBienvenida.crema,
              ),
              child:
                  _loading
                      ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Iniciando sesión',
                        ),
                      )
                      : Stack(
                        alignment: Alignment.center,
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 27),
                            child: Text(
                              'Iniciar sesión',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const Align(
                            alignment: Alignment.centerRight,
                            child: Icon(Icons.arrow_forward, size: 18),
                          ),
                        ],
                      ),
            ),
            TextButton(
              onPressed: _loading ? null : _forgotPassword,
              style: TextButton.styleFrom(
                foregroundColor: EstiloBienvenida.verde,
              ),
              child: const Text(
                '¿Olvidaste tu contraseña?',
                textAlign: TextAlign.center,
              ),
            ),
            OutlinedButton(
              onPressed: _loading ? null : _abrirRegistro,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: formaBoton,
                foregroundColor: EstiloBienvenida.verde,
                side: const BorderSide(color: EstiloBienvenida.verde),
              ),
              child: const Text('Crear cuenta'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _campo(String etiqueta, Widget input) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(
        child: Text(
          etiqueta,
          style: const TextStyle(
            color: EstiloBienvenida.verde,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Semantics(label: etiqueta, child: input),
    ],
  );

  void _abrirRegistro() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const SignupScreen(),
        transitionDuration: const Duration(milliseconds: 400),
        transitionsBuilder:
            (_, animacion, __, child) => SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(animacion),
              child: child,
            ),
      ),
    );
  }
}

class _RetratoIngreso extends StatelessWidget {
  const _RetratoIngreso();

  @override
  Widget build(BuildContext context) => const Image(
    image: EstiloBienvenida.retrato,
    fit: BoxFit.cover,
    alignment: Alignment.topCenter,
    excludeFromSemantics: true,
  );
}
