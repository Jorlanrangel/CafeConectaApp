import 'package:flutter/material.dart';

import '../../core/acciones_pdf.dart';
import 'comprobante_liquidacion.dart';
import 'liquidacion.dart';
import 'liquidacion_widgets.dart';

class AccionesComprobante extends StatelessWidget {
  const AccionesComprobante({super.key, required this.registro});

  final Liquidacion registro;

  @override
  Widget build(BuildContext context) => PanelLiquidacion(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Comprobante PDF',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: tintaLiquidacion,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        AccionesPdf(
          color: verdeLiquidacion,
          nombre: nombreComprobanteLiquidacion(registro),
          generar: () => generarComprobanteLiquidacion(registro),
        ),
      ],
    ),
  );
}
