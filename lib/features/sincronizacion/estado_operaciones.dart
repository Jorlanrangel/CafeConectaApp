import 'package:flutter/material.dart';

import 'operaciones_finca.dart';

class EstadoOperaciones extends StatelessWidget {
  const EstadoOperaciones({
    super.key,
    required this.operaciones,
    required this.tipo,
  });

  final OperacionesFinca operaciones;
  final TipoOperacionFinca tipo;

  String get _plural =>
      tipo == TipoOperacionFinca.venta ? 'ventas' : 'liquidaciones';
  String get _singular =>
      tipo == TipoOperacionFinca.venta ? 'venta' : 'liquidación';

  Iterable<OperacionFinca> get _registros =>
      operaciones.cola.pendientes.where((registro) => registro.tipo == tipo);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: operaciones.cola,
    builder: (context, _) {
      final total = _registros.length;
      if (total == 0 && !operaciones.cola.errorLocal) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (total > 0)
            TextButton.icon(
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(
                total == 1
                    ? '1 $_singular pendiente'
                    : '$total $_plural pendientes',
              ),
              onPressed: () => _verPendientes(context),
            ),
          if (operaciones.cola.errorLocal)
            const Text(
              'No se pudieron revisar todos los registros guardados en el teléfono.',
            ),
        ],
      );
    },
  );

  void _verPendientes(BuildContext context) {
    showDialog<void>(
      context: context,
      builder:
          (context) => ListenableBuilder(
            listenable: operaciones.cola,
            builder:
                (context, _) => AlertDialog(
                  title: Text(
                    tipo == TipoOperacionFinca.venta
                        ? 'Ventas pendientes'
                        : 'Liquidaciones pendientes',
                  ),
                  scrollable: true,
                  content: SizedBox(
                    width: 420,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_registros.isEmpty)
                          const Text('Todos los registros se sincronizaron.'),
                        for (final registro in _registros)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(registro.descripcion),
                            subtitle: Text(
                              operaciones.cola.rechazo(registro.id) ??
                                  'Guardado en el teléfono. Pendiente de confirmación.',
                            ),
                            trailing:
                                operaciones.cola.rechazo(registro.id) == null
                                    ? null
                                    : IconButton(
                                      tooltip: 'Descartar registro rechazado',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed:
                                          () => _confirmarDescarte(
                                            context,
                                            registro,
                                          ),
                                    ),
                          ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _confirmarDescarte(
    BuildContext context,
    OperacionFinca registro,
  ) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('¿Descartar este registro?'),
            content: const Text(
              'Se quitará la solicitud rechazada del teléfono. Puedes volver a prepararla con los datos actualizados.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Descartar'),
              ),
            ],
          ),
    );
    if (confirmado != true || !context.mounted) return;
    try {
      await operaciones.cola.descartarRechazada(registro.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo descartar el registro.')),
        );
      }
    }
  }
}
