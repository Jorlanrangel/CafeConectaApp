import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/login_screen.dart';
import 'estilo_bienvenida.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.inicioConSesion});

  final Future<Widget?>? inicioConSesion;

  static const animacion = AssetImage(
    'lib/features/splash/fotos/apertura-3d.webp',
  );
  static const fondo = Color(0xFF032015);
  static const totalFotogramas = 82;
  static const duracionUltimoFotograma = Duration(milliseconds: 1099);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _transicionIngreso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _panel = _transicionIngreso.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );

  Timer? _limiteApertura;
  Timer? _pausaFinal;
  bool _mostrarIngreso = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _limiteApertura?.cancel();
      _pausaFinal?.cancel();
      _mostrarIngreso = true;
      _transicionIngreso.value = 1;
    } else if (!_mostrarIngreso && _limiteApertura == null) {
      precacheImage(EstiloBienvenida.retrato, context);
      _limiteApertura = Timer(
        const Duration(milliseconds: 4550),
        _abrirIngreso,
      );
    }
  }

  void _abrirIngreso() {
    if (!mounted || _mostrarIngreso) return;
    _limiteApertura?.cancel();
    _pausaFinal?.cancel();
    setState(() => _mostrarIngreso = true);
    _transicionIngreso.forward();
  }

  @override
  void dispose() {
    _limiteApertura?.cancel();
    _pausaFinal?.cancel();
    _transicionIngreso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: SplashScreen.fondo,
    child: AnimatedSwitcher(
      duration:
          MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 420),
      child:
          _mostrarIngreso
              ? KeyedSubtree(key: const ValueKey('ingreso'), child: _ingreso())
              : _apertura(),
    ),
  );

  Widget _ingreso() {
    final ingreso = LoginScreen(entrada: _panel);
    final inicio = widget.inicioConSesion;
    if (inicio == null) return ingreso;
    return FutureBuilder<Widget?>(
      future: inicio,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const ColoredBox(color: SplashScreen.fondo);
        }
        return snapshot.data ?? ingreso;
      },
    );
  }

  Widget _apertura() => AnnotatedRegion<SystemUiOverlayStyle>(
    key: const ValueKey('animacion-apertura'),
    value: const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: SplashScreen.fondo,
      systemNavigationBarDividerColor: SplashScreen.fondo,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
    child: Scaffold(
      backgroundColor: SplashScreen.fondo,
      body: SizedBox.expand(
        child: Image(
          image: SplashScreen.animacion,
          fit: BoxFit.contain,
          semanticLabel: 'Café Conecta',
          frameBuilder: (context, child, frame, _) {
            if (frame != null && frame >= SplashScreen.totalFotogramas - 1) {
              _pausaFinal ??= Timer(
                SplashScreen.duracionUltimoFotograma,
                _abrirIngreso,
              );
            }
            return child;
          },
          errorBuilder: (context, error, stackTrace) {
            _pausaFinal ??= Timer(Duration.zero, _abrirIngreso);
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
}
