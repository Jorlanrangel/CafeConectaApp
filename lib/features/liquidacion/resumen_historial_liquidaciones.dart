import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart' show formatoNumero;

import 'liquidacion.dart';
import 'liquidacion_widgets.dart';

class ResumenHistorial {
  const ResumenHistorial({
    required this.montosPorDia,
    required this.cantidadAnual,
    required this.incompleto,
  });

  factory ResumenHistorial.calcular(
    Iterable<Liquidacion> registros, {
    required DateTime ahora,
  }) {
    final hoy = ahora.toLocal();
    final ultimoDiaMes = DateTime(hoy.year, hoy.month + 1, 0).day;
    final ultimoDiaHaceUnAnio = DateTime(hoy.year - 1, hoy.month + 1, 0).day;
    final inicioAnual = DateTime(
      hoy.year - 1,
      hoy.month,
      math.min(hoy.day, ultimoDiaHaceUnAnio),
    );
    final montos = List.filled(ultimoDiaMes, 0.0);
    var cantidadAnual = 0;
    var incompleto = false;
    for (final registro in registros) {
      final fecha = registro.fecha?.toLocal();
      if (fecha == null) {
        incompleto = true;
        continue;
      }
      if (fecha.isAfter(hoy)) continue;
      if (!fecha.isBefore(inicioAnual)) cantidadAnual++;
      if (fecha.year != hoy.year || fecha.month != hoy.month) continue;

      final monto = registro.total;
      if (monto == null) {
        incompleto = true;
      } else {
        montos[fecha.day - 1] += monto;
      }
    }
    return ResumenHistorial(
      montosPorDia: List.unmodifiable(montos),
      cantidadAnual: cantidadAnual,
      incompleto: incompleto,
    );
  }

  final List<double> montosPorDia;
  final int cantidadAnual;
  final bool incompleto;

  double get mes => montosPorDia.fold(0.0, (total, monto) => total + monto);
}

class ResumenHistorialLiquidaciones extends StatelessWidget {
  const ResumenHistorialLiquidaciones({super.key, required this.resumen});

  final ResumenHistorial resumen;

  @override
  Widget build(BuildContext context) {
    final estilos = Theme.of(context).textTheme;
    final montos = resumen.montosPorDia;
    final maximo = montos.fold(0.0, math.max);
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Monto liquidado en el mes actual',
                style: estilos.titleMedium?.copyWith(
                  color: tintaLiquidacion,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                formatoCOP(resumen.mes),
                style: estilos.titleMedium?.copyWith(
                  color: verdeLiquidacion,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (maximo == 0)
            const Text(
              'Sin montos registrados este mes.',
              style: TextStyle(color: tenueLiquidacion),
            )
          else ...[
            DecoratedBox(
              decoration: BoxDecoration(
                color: fondoLiquidacion,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: SizedBox(
                  height: 64,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < montos.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            child: FractionallySizedBox(
                              alignment: Alignment.bottomCenter,
                              heightFactor: montos[i] / maximo,
                              child: Tooltip(
                                message:
                                    'Día ${i + 1} · ${formatoCOP(montos[i])}',
                                child: const DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: verdeLiquidacion,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Día 1',
                    style: TextStyle(color: tenueLiquidacion),
                  ),
                  Text(
                    'Día ${montos.length}',
                    style: const TextStyle(color: tenueLiquidacion),
                  ),
                ],
              ),
            ),
          ],
          if (resumen.incompleto) ...[
            const SizedBox(height: 10),
            Text(
              'Las liquidaciones sin fecha quedan fuera del resumen. Para la gráfica también se necesita el monto.',
              style: estilos.bodySmall?.copyWith(color: tenueLiquidacion),
            ),
          ],
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: claroLiquidacion,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 20,
                    color: verdeLiquidacion,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('Liquidaciones en los últimos 12 meses'),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatoNumero(resumen.cantidadAnual),
                    style: estilos.titleMedium?.copyWith(
                      color: verdeLiquidacion,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
