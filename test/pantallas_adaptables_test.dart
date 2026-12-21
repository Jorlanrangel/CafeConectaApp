import 'package:cafeconecta_aplication/core/theme/app_theme.dart';
import 'package:cafeconecta_aplication/features/auth/login_screen.dart';
import 'package:cafeconecta_aplication/features/auth/signup_screen.dart';
import 'package:cafeconecta_aplication/features/home/navegacion_inicio.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:cafeconecta_aplication/fincas/fincas_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void configurarVista(WidgetTester tester, Size tamano) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = tamano;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
    'la sección permanece montada al mover la navegación al lateral',
    (tester) async {
      configurarVista(tester, const Size(320, 568));
      var indice = 3;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder:
                (context, actualizar) => NavegacionInicio(
                  indice: indice,
                  seleccionar: (i) => actualizar(() => indice = i),
                  contenido: const Padding(
                    padding: EdgeInsets.all(24),
                    child: TextField(),
                  ),
                ),
          ),
        ),
      );
      expect(find.byType(BottomNavigationBar), findsOneWidget);
      await tester.enterText(find.byType(TextField), '15,5');
      for (final (tamano, lateral) in [
        (const Size(740, 280), true),
        (const Size(1024, 768), true),
        (const Size(900, 1100), true),
        (const Size(390, 844), false),
        (const Size(320, 568), false),
      ]) {
        tester.view.physicalSize = tamano;
        await tester.pumpAndSettle();
        expect(
          find.byType(NavigationRail),
          lateral ? findsOneWidget : findsNothing,
        );
        expect(find.widgetWithText(TextField, '15,5'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byIcon(Icons.sell_outlined));
      await tester.pumpAndSettle();
      expect(indice, 1);
      tester.view.physicalSize = const Size(740, 280);
      await tester.pumpAndSettle();
      final ultimaSeccion = find.byTooltip('Estadísticas');
      await tester.ensureVisible(ultimaSeccion);
      await tester.tap(ultimaSeccion);
      await tester.pumpAndSettle();
      expect(indice, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'el acceso permite llegar a los botones en un móvil pequeño y en horizontal',
    (tester) async {
      configurarVista(tester, const Size(320, 568));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
          home: const LoginScreen(),
        ),
      );
      final cuenta = find.widgetWithText(OutlinedButton, 'Crear cuenta');
      await tester.ensureVisible(cuenta);
      await tester.pumpAndSettle();
      expect(cuenta.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(812, 375);
      await tester.pumpAndSettle();
      final foto = tester.getRect(find.byType(Image));
      expect(
        foto.right,
        lessThan(tester.getTopLeft(find.byType(TextFormField).first).dx),
      );
      await tester.ensureVisible(cuenta);
      await tester.pumpAndSettle();
      expect(cuenta.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1024, 768);
      await tester.pumpAndSettle();
      await tester.ensureVisible(cuenta);
      await tester.tap(cuenta);
      await tester.pumpAndSettle();
      expect(find.byType(SignupScreen), findsOneWidget);
      expect(
        tester.getSize(find.byType(TextFormField).first).width,
        lessThan(580),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('las tarjetas de finca pasan de una a dos columnas', (
    tester,
  ) async {
    configurarVista(tester, const Size(320, 740));
    final fincas =
        ['Finca Alba', 'Finca Brisa']
            .map(
              (nombre) => FincaModel(
                id: nombre,
                nombre: nombre,
                departamento: 'Caldas',
                municipio: 'Manizales',
                vereda: 'La Esperanza',
                altura: 1500,
                hectareas: 2,
                creadaEn: DateTime(2026),
              ),
            )
            .toList();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: FincasScreen(fincas: Stream.value(fincas)),
      ),
    );
    await tester.pumpAndSettle();
    final primera = find.text('Finca Alba');
    final segunda = find.text('Finca Brisa');
    expect(tester.getTopLeft(primera).dx, tester.getTopLeft(segunda).dx);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(primera).dy, tester.getTopLeft(segunda).dy);
    expect(
      tester.getTopLeft(primera).dx,
      lessThan(tester.getTopLeft(segunda).dx),
    );
    expect(tester.takeException(), isNull);
  });
}
