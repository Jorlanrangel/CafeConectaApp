import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../liquidacion/liquidacion_widgets.dart';
import 'gasto_finca.dart';

String importeGasto(int centavos) => formatoCOP(centavos / 100);

IconData iconoGasto(CategoriaGasto categoria) => switch (categoria) {
  CategoriaGasto.abono => Icons.compost_outlined,
  CategoriaGasto.trabajosManuales => Icons.handyman_outlined,
  CategoriaGasto.pagosObreros => Icons.groups_outlined,
  CategoriaGasto.envio => Icons.local_shipping_outlined,
  CategoriaGasto.fertilizante => Icons.science_outlined,
  CategoriaGasto.comida => Icons.restaurant_outlined,
  CategoriaGasto.otros => Icons.receipt_long_outlined,
};

class GraficaMensualGastos extends StatelessWidget {
  const GraficaMensualGastos({
    super.key,
    required this.resumen,
    required this.alSeleccionar,
  });

  final ResumenGastosFinca resumen;
  final ValueChanged<int> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    final mayor = resumen.porMes.fold(0, math.max);
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Gastos por mes · ${resumen.anio}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: tintaLiquidacion,
            ),
          ),
          const SizedBox(height: 16),
          if (mayor == 0)
            const Text(
              'Aún no hay gastos registrados para este año.',
              style: TextStyle(color: tenueLiquidacion),
            )
          else
            LayoutBuilder(
              builder:
                  (context, dimensiones) => SizedBox(
                    height: 175,
                    child: BarChart(
                      BarChartData(
                        maxY: mayor * 1.18,
                        alignment: BarChartAlignment.spaceBetween,
                        borderData: FlBorderData(show: false),
                        gridData: const FlGridData(drawVerticalLine: false),
                        titlesData: FlTitlesData(
                          show: true,
                          leftTitles: const AxisTitles(),
                          rightTitles: const AxisTitles(),
                          topTitles: const AxisTitles(),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 25,
                              getTitlesWidget:
                                  (valor, meta) => Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      mesesGastos[valor.toInt()].substring(
                                        0,
                                        3,
                                      ),
                                      style: TextStyle(
                                        fontSize: 9,
                                        color:
                                            valor.toInt() + 1 == resumen.mes
                                                ? verdeLiquidacion
                                                : tenueLiquidacion,
                                        fontWeight:
                                            valor.toInt() + 1 == resumen.mes
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                        barGroups: [
                          for (final (i, total) in resumen.porMes.indexed)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: total.toDouble(),
                                  width: math.min(
                                    22,
                                    dimensiones.maxWidth / 19,
                                  ),
                                  color:
                                      i + 1 == resumen.mes
                                          ? verdeLiquidacion
                                          : const Color(0xFF98B8A0),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(5),
                                  ),
                                ),
                              ],
                            ),
                        ],
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipItem:
                                (grupo, _, __, ___) => BarTooltipItem(
                                  '${mesesGastos[grupo.x]}\n${importeGasto(resumen.porMes[grupo.x])}',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                          ),
                          touchCallback: (evento, respuesta) {
                            final indice =
                                respuesta?.spot?.touchedBarGroupIndex;
                            if (evento is FlTapUpEvent && indice != null) {
                              alSeleccionar(indice + 1);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
            ),
        ],
      ),
    );
  }
}

class CategoriasGastos extends StatelessWidget {
  const CategoriasGastos({
    super.key,
    required this.totales,
    required this.seleccionada,
    required this.alSeleccionar,
  });

  final Map<CategoriaGasto, int> totales;
  final CategoriaGasto? seleccionada;
  final ValueChanged<CategoriaGasto?> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    final total = totales.values.fold(0, (suma, valor) => suma + valor);
    final categorias =
        CategoriaGasto.values.toList()..sort((a, b) {
          final orden = totales[b]!.compareTo(totales[a]!);
          return orden == 0 ? a.index.compareTo(b.index) : orden;
        });
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Gastos por categoría',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: tintaLiquidacion,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          for (final categoria in categorias)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap:
                  () => alSeleccionar(
                    seleccionada == categoria ? null : categoria,
                  ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          iconoGasto(categoria),
                          color: verdeLiquidacion,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            categoria.etiqueta,
                            style: TextStyle(
                              color: tintaLiquidacion,
                              fontWeight:
                                  seleccionada == categoria
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            importeGasto(totales[categoria]!),
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              color: tintaLiquidacion,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          seleccionada == categoria
                              ? Icons.check_circle
                              : Icons.chevron_right,
                          color: verdeLiquidacion,
                          size: 17,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: total == 0 ? 0 : totales[categoria]! / total,
                      color:
                          seleccionada == categoria
                              ? verdeLiquidacion
                              : const Color(0xFF79A084),
                      backgroundColor: claroLiquidacion,
                      borderRadius: BorderRadius.circular(4),
                      minHeight: 5,
                      semanticsLabel: categoria.etiqueta,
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
