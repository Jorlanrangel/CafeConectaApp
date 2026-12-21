import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/splash_screen.dart';
import 'features/home/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  final sesion = FirebaseAuth.instance.authStateChanges().first;
  runApp(
    CafeConectaApp(
      inicioConSesion: sesion.then<Widget?>(
        (usuario) => usuario == null ? null : const HomeScreen(),
        onError: (Object _) => null,
      ),
    ),
  );
}

class CafeConectaApp extends StatelessWidget {
  const CafeConectaApp({super.key, this.inicioConSesion});

  final Future<Widget?>? inicioConSesion;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CafeConecta',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: SplashScreen(inicioConSesion: inicioConSesion),
    );
  }
}
