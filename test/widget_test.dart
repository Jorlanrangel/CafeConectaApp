import 'package:cafeconecta_aplication/features/auth/login_screen.dart';
import 'package:cafeconecta_aplication/features/auth/signup_screen.dart';
import 'package:cafeconecta_aplication/features/splash/splash_screen.dart';
import 'package:cafeconecta_aplication/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _BundleSinApertura extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == SplashScreen.animacion.assetName) {
      throw FlutterError('Apertura no disponible');
    }
    return rootBundle.load(key);
  }
}

void main() {
  testWidgets('Abre con la sesión restaurada sin pedir las credenciales', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: CafeConectaApp(
          inicioConSesion: Future.value(const Scaffold(body: Text('Mi finca'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mi finca'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('La bienvenida pasa al formulario y permite abrir el registro', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const CafeConectaApp());
    final apertura = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image == SplashScreen.animacion,
    );
    expect(apertura, findsOneWidget);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      SplashScreen.fondo,
    );
    expect(find.byType(LoginScreen), findsNothing);

    // Los fotogramas se decodifican fuera del reloj simulado de Flutter.
    var tiempoAnimado = Duration.zero;
    for (
      var i = 0;
      i < 170 && find.byType(LoginScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
      await tester.pump(const Duration(milliseconds: 40));
      tiempoAnimado += const Duration(milliseconds: 40);
    }
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tiempoAnimado.inMilliseconds, inInclusiveRange(4000, 4600));
    await tester.pumpAndSettle();
    expect(find.text('Bienvenido'), findsOneWidget);
    expect(apertura, findsNothing);
    final pantallaIngreso = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(pantallaIngreso.backgroundColor, Colors.white);

    final entrar = find.widgetWithText(FilledButton, 'Iniciar sesión');
    await tester.ensureVisible(entrar);
    await tester.tap(entrar);
    await tester.pumpAndSettle();
    expect(find.text('Ingresa tu correo electrónico'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña'), findsWidgets);

    final registro = find.widgetWithText(OutlinedButton, 'Crear cuenta');
    await tester.ensureVisible(registro);
    await tester.tap(registro);
    await tester.pumpAndSettle();
    expect(find.byType(SignupScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('La bienvenida respeta la preferencia de reducir movimiento', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: CafeConectaApp(),
      ),
    );

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image == SplashScreen.animacion,
      ),
      findsNothing,
    );
  });

  testWidgets('si falla la apertura, el inicio de sesión queda accesible', (
    tester,
  ) async {
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _BundleSinApertura(),
        child: const CafeConectaApp(),
      ),
    );

    for (
      var i = 0;
      i < 10 && find.byType(LoginScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
