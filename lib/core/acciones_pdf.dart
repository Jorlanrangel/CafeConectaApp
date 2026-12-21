import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class AccionesPdf extends StatefulWidget {
  const AccionesPdf({
    super.key,
    required this.nombre,
    required this.generar,
    this.color,
  });

  final String nombre;
  final Future<Uint8List> Function() generar;
  final Color? color;

  @override
  State<AccionesPdf> createState() => _AccionesPdfState();
}

class _AccionesPdfState extends State<AccionesPdf> {
  bool _ocupado = false;

  Future<void> _exportar({required bool compartir, Rect? origen}) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final archivo = '${widget.nombre}.pdf';
    try {
      final bytes = await widget.generar();
      if (!mounted) return;
      if (compartir) {
        await Share.shareXFiles(
          [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: [archivo],
          sharePositionOrigin: origen,
        );
      } else {
        final ruta = await FilePicker.platform.saveFile(
          dialogTitle: 'Guardar PDF',
          fileName: archivo,
          bytes: bytes,
          type: FileType.custom,
          allowedExtensions: const ['pdf'],
        );
        if ((ruta != null || kIsWeb) && mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('PDF guardado · $archivo')));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              compartir
                  ? 'No se pudo compartir el PDF. Puedes descargarlo e intentarlo de nuevo.'
                  : 'No se pudo guardar el PDF. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: widget.color),
            onPressed: _ocupado ? null : () => _exportar(compartir: false),
            icon: const Icon(Icons.download_outlined),
            label: const Text('Descargar PDF'),
          ),
          if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux)
            Builder(
              builder:
                  (context) => OutlinedButton.icon(
                    onPressed:
                        _ocupado
                            ? null
                            : () {
                              final caja =
                                  context.findRenderObject()! as RenderBox;
                              _exportar(
                                compartir: true,
                                origen:
                                    caja.localToGlobal(Offset.zero) & caja.size,
                              );
                            },
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Compartir'),
                  ),
            ),
        ],
      ),
      if (_ocupado) ...[
        const SizedBox(height: 8),
        const LinearProgressIndicator(),
      ],
    ],
  );
}
