import 'package:flutter/material.dart';

class NavegacionInicio extends StatelessWidget {
  const NavegacionInicio({
    super.key,
    required this.indice,
    required this.seleccionar,
    required this.contenido,
  });

  final int indice;
  final ValueChanged<int> seleccionar;
  final Widget contenido;

  static const _verde = Color(0xFF28613E);
  static const _fondo = Color(0xFFF5F7F0);
  static const _hoja = Color(0xFFE7F1E4);
  static const _destinos = [
    (Icons.home_outlined, Icons.home, 'Inicio'),
    (Icons.sell_outlined, Icons.sell, 'Ventas'),
    (Icons.landscape_outlined, Icons.landscape, 'Fincas'),
    (Icons.shopping_basket_outlined, Icons.shopping_basket, 'Recolección'),
    (Icons.bar_chart_outlined, Icons.bar_chart, 'Estadísticas'),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, limites) {
      final pantalla = MediaQuery.sizeOf(context);
      final ancho = limites.maxWidth - MediaQuery.paddingOf(context).horizontal;
      final lateral = ancho >= 840 || (ancho >= 600 && pantalla.height < 500);
      final etiquetas =
          ancho >= 360 && MediaQuery.textScalerOf(context).scale(11) <= 14;
      return Scaffold(
        backgroundColor: _fondo,
        body: SafeArea(
          top: false,
          bottom: lateral,
          child: Row(
            children: [
              if (lateral)
                SafeArea(bottom: false, child: _barraLateral(etiquetas)),
              Expanded(key: const ValueKey('seccion-inicio'), child: contenido),
            ],
          ),
        ),
        bottomNavigationBar: lateral ? null : _barraInferior(etiquetas),
      );
    },
  );

  Widget _barraLateral(bool etiquetas) => LayoutBuilder(
    builder:
        (context, limites) => ColoredBox(
          color: Colors.white,
          child: SingleChildScrollView(
            child: SizedBox(
              height:
                  limites.maxHeight.clamp(390.0, double.infinity).toDouble(),
              child: NavigationRail(
                selectedIndex: indice,
                onDestinationSelected: seleccionar,
                backgroundColor: Colors.white,
                indicatorColor: _hoja,
                labelType:
                    etiquetas
                        ? NavigationRailLabelType.selected
                        : NavigationRailLabelType.none,
                selectedIconTheme: const IconThemeData(color: _verde),
                destinations: [
                  for (final (icono, activo, titulo) in _destinos)
                    NavigationRailDestination(
                      icon: Tooltip(message: titulo, child: Icon(icono)),
                      selectedIcon: Tooltip(
                        message: titulo,
                        child: Icon(activo),
                      ),
                      label: Text(titulo),
                    ),
                ],
              ),
            ),
          ),
        ),
  );

  Widget _barraInferior(bool etiquetas) => Container(
    margin: const EdgeInsets.fromLTRB(12, 3, 12, 8),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFDCE7DA)),
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1120352A),
          blurRadius: 12,
          offset: Offset(0, -3),
        ),
      ],
    ),
    child: BottomNavigationBar(
      currentIndex: indice,
      onTap: seleccionar,
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: _verde,
      unselectedItemColor: const Color(0xFF526458),
      selectedFontSize: 11,
      unselectedFontSize: 11,
      selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
      showSelectedLabels: etiquetas,
      showUnselectedLabels: etiquetas,
      elevation: 0,
      items: [
        for (final (icono, activo, titulo) in _destinos)
          BottomNavigationBarItem(
            icon: Icon(icono),
            activeIcon: DecoratedBox(
              decoration: BoxDecoration(
                color: _hoja,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 2,
                ),
                child: Icon(activo, size: 20),
              ),
            ),
            label: titulo,
            tooltip: titulo,
          ),
      ],
    ),
  );
}
