import 'package:flutter/material.dart';

import 'recoleccion_service.dart' show ErrorRecoleccion;

const recoleccionVerde = Color(0xFF28613E);
const recoleccionTinta = Color(0xFF20352A);
const recoleccionFondo = Color(0xFFF5F7F0);
const recoleccionHoja = Color(0xFFE7F1E4);
const recoleccionBorde = Color(0xFFDCE7DA);
const recoleccionSecundario = Color(0xFF526458);
const recoleccionRojo = Color(0xFFA63340);

String nombreTrabajadorRecoleccion(String nombre) =>
    nombre.trim().isEmpty ? 'Trabajador sin nombre' : nombre;

String mensajeRecoleccion(Object error, String generico) =>
    error is ErrorRecoleccion ? error.mensaje : generico;

class PanelRecoleccion extends StatelessWidget {
  const PanelRecoleccion({
    super.key,
    required this.child,
    this.color = Colors.white,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: color == Colors.white ? recoleccionBorde : color),
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );
}

class TituloRecoleccion extends StatelessWidget {
  const TituloRecoleccion(this.titulo, this.icono, {super.key});

  final String titulo;
  final IconData icono;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icono, color: recoleccionVerde, size: 21),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          titulo,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: recoleccionTinta,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}

class EstadoRecoleccion extends StatelessWidget {
  const EstadoRecoleccion(
    this.texto, {
    super.key,
    this.cargando = false,
    this.reintentar,
  });

  final String texto;
  final bool cargando;
  final VoidCallback? reintentar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (cargando)
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(Icons.info_outline, color: recoleccionVerde, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(color: recoleccionSecundario),
            ),
          ),
        ],
      ),
      if (reintentar != null)
        TextButton.icon(
          onPressed: reintentar,
          icon: const Icon(Icons.refresh),
          label: const Text('Reintentar'),
        ),
    ],
  );
}
