import 'package:flutter/material.dart';

abstract final class EstiloBienvenida {
  static const retrato = AssetImage(
    'lib/features/splash/fotos/caficultor-bienvenida.jpg',
  );

  static const oscuro = Color(0xFF17281F);
  static const crema = Color(0xFFF9F7EE);
  static const verde = Color(0xFF1E432E);
  static const texto = Color(0xFF183122);
  static const textoSecundario = Color(0xFF5C695F);
  static const borde = Color(0xFFC4D2C0);
  static const titulo = TextStyle(
    fontFamily: 'serif',
    fontFamilyFallback: ['Georgia', 'Noto Serif'],
    fontWeight: FontWeight.w400,
    height: 1.12,
  );
}
