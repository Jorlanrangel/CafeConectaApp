import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';
import 'cola_cosechas.dart';
import 'recoleccion_widgets.dart';

class CosechasPendientesPanel extends StatelessWidget {
  const CosechasPendientesPanel({super.key, required this.cola});

  final ColaCosechas cola;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: cola,
    builder: (context, _) {
      final registros = cola.pendientes;
      if (registros.isEmpty && !cola.errorLocal) return const SizedBox.shrink();

      final kilos = registros.fold(
        0.0,
        (total, cosecha) => total + cosecha.kilos,
      );
      final porRevisar =
          registros
              .where((cosecha) => cola.rechazo(cosecha.id!) != null)
              .length;
      final cantidad =
          registros.length == 1
              ? '1 registro'
              : '${registros.length} registros';
      final descripcion = [
        if (registros.isNotEmpty)
          '$cantidad · ${formatoNumero(kilos)} kg guardados en este dispositivo',
        if (porRevisar > 0) '$porRevisar por revisar',
        if (cola.errorLocal) 'Algunos registros locales no están disponibles.',
      ].join('\n');

      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: recoleccionHoja,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: recoleccionBorde),
          ),
          child: ListTile(
            leading: const Icon(
              Icons.cloud_upload_outlined,
              color: recoleccionVerde,
            ),
            title: const Text(
              'Recolecciones pendientes',
              style: TextStyle(
                color: recoleccionTinta,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              descripcion,
              style: const TextStyle(color: recoleccionSecundario),
            ),
            trailing: const Icon(Icons.chevron_right, color: recoleccionVerde),
            onTap: () => _verPendientes(context),
          ),
        ),
      );
    },
  );

  void _verPendientes(BuildContext context) {
    showDialog<void>(
      context: context,
      builder:
          (context) => ListenableBuilder(
            listenable: cola,
            builder: (context, _) {
              final registros = cola.pendientes.toList();
              return AlertDialog(
                scrollable: true,
                title: const Text('Recolecciones pendientes'),
                content: SizedBox(
                  width: 380,
                  child:
                      registros.isEmpty
                          ? Text(
                            cola.errorLocal
                                ? 'Algunos registros locales no están disponibles.'
                                : 'Todas las recolecciones se sincronizaron.',
                          )
                          : SizedBox(
                            height: 240,
                            child: ListView.builder(
                              itemCount: registros.length,
                              itemBuilder: (context, index) {
                                final cosecha = registros[index];
                                final estado =
                                    cola.rechazo(cosecha.id!) ??
                                    'Pendiente de sincronizar';
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    nombreTrabajadorRecoleccion(
                                      cosecha.trabajadorNombre,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${cosecha.fincaNombre} · ${cosecha.loteNombre}\n'
                                    '${formatoNumero(cosecha.kilos)} kg\n$estado',
                                  ),
                                );
                              },
                            ),
                          ),
                ),
                actions: [
                  if (registros.isNotEmpty)
                    TextButton(
                      onPressed:
                          () => cola.sincronizar(revisarRechazadas: true),
                      child: const Text('Reintentar'),
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cerrar'),
                  ),
                ],
              );
            },
          ),
    );
  }
}
