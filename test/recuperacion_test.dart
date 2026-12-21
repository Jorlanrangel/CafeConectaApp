import 'package:cafeconecta_aplication/features/auth/recuperacion_screen.dart';
import 'package:cafeconecta_aplication/features/auth/recuperacion_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecuperacionPrueba implements RecuperacionService {
  final envios = <String>[];
  final retos = <String>[];
  (String, String)? actualizacion;
  bool disponible = true;
  String? correoDelEnlace;

  @override
  Future<CodigoRecuperacion> enviar(String correo) async {
    if (!disponible) throw const ErrorRecuperacion('sin_servicio_codigo');
    envios.add(correo);
    return (
      id: 'reto-${envios.length}',
      vigencia: const Duration(seconds: 90),
      reenvio: const Duration(seconds: 30),
    );
  }

  @override
  Future<String> verificar(String correo, String id, String codigo) async {
    retos.add(id);
    if (codigo != '123456') throw const ErrorRecuperacion('codigo_invalido');
    return 'autorizacion-firebase';
  }

  @override
  Future<void> actualizar(String autorizacion, String contrasena) async {
    actualizacion = (autorizacion, contrasena);
  }

  @override
  Future<void> enviarEnlace(String correo) async {
    correoDelEnlace = correo;
  }
}

void main() {
  Finder campo(String clave) => find.byKey(ValueKey(clave));

  Future<void> abrir(WidgetTester tester, _RecuperacionPrueba servicio) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => Navigator.of(context).push<String>(
                        MaterialPageRoute(
                          builder:
                              (_) => RecuperacionScreen(servicio: servicio),
                        ),
                      ),
                  child: const Text('Volver a inicio de sesión'),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Volver a inicio de sesión'));
    await tester.pumpAndSettle();
    await tester.enterText(campo('correo'), 'ana@ejemplo.com');
    await tester.tap(find.text('Enviar código'));
    await tester.pumpAndSettle();
  }

  testWidgets('solo un código válido permite cambiar la contraseña', (
    tester,
  ) async {
    final servicio = _RecuperacionPrueba();
    await abrir(tester, servicio);

    expect(servicio.envios, ['ana@ejemplo.com']);
    expect(find.textContaining('El código vence en'), findsOneWidget);
    await tester.enterText(campo('codigo'), '123450');
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();
    expect(find.textContaining('El código es incorrecto'), findsOneWidget);
    expect(campo('contrasena'), findsNothing);

    await tester.enterText(campo('codigo'), '123456');
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();
    await tester.enterText(campo('contrasena'), 'Nueva123!');
    await tester.enterText(campo('confirmacion'), 'Distinta123!');
    final actualizar = find.text('Actualizar contraseña');
    await tester.ensureVisible(actualizar);
    await tester.tap(actualizar);
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas deben coincidir.'), findsOneWidget);
    expect(servicio.actualizacion, isNull);

    await tester.enterText(campo('confirmacion'), 'Nueva123!');
    await tester.ensureVisible(actualizar);
    await tester.tap(actualizar);
    await tester.pumpAndSettle();
    expect(servicio.actualizacion, ('autorizacion-firebase', 'Nueva123!'));
    expect(find.text('Volver a inicio de sesión'), findsOneWidget);
  });

  testWidgets('conserva el enlace mientras no exista el servidor', (
    tester,
  ) async {
    final servicio = _RecuperacionPrueba()..disponible = false;
    await abrir(tester, servicio);
    await tester.tap(find.text('Enviar enlace de recuperación'));
    await tester.pumpAndSettle();
    expect(servicio.correoDelEnlace, 'ana@ejemplo.com');
    expect(find.text('Volver a inicio de sesión'), findsOneWidget);
  });
}
