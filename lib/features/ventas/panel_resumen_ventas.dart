import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';
import 'resumen_ventas.dart';
import 'ventas_widgets.dart';

class PanelResumenVentas extends StatelessWidget {
  const PanelResumenVentas({super.key, required this.resumen});

  final ResumenVentas resumen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Indicadores(resumen),
      const SizedBox(height: 12),
      _MejorComprador(resumen.mejorComprador),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, espacio) {
          final evolucion = _Evolucion(resumen);
          final tipos = _PorTipo(resumen.porTipo);
          return espacio.maxWidth >= 680
              ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: evolucion),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: tipos),
                ],
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [evolucion, const SizedBox(height: 12), tipos],
              );
        },
      ),
    ],
  );
}

class _Indicadores extends StatelessWidget {
  const _Indicadores(this.resumen);

  final ResumenVentas resumen;

  @override
  Widget build(BuildContext context) => PanelVentas(
    color: ventasVerde,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.payments_outlined, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ingresos por ventas',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          formatoCOP(resumen.monto),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 20,
          runSpacing: 12,
          children: [
            _cifra('Latas vendidas', formatoNumero(resumen.latas)),
            _cifra('Ventas', formatoNumero(resumen.cantidad)),
            _cifra(
              'Precio promedio por lata',
              formatoCOP(resumen.precioPromedio),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _cifra(String titulo, String valor) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: const TextStyle(color: Colors.white70)),
      Text(
        valor,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
    ],
  );
}

class _MejorComprador extends StatelessWidget {
  const _MejorComprador(this.compras);

  final Compras? compras;

  @override
  Widget build(BuildContext context) {
    final mejor = compras;
    return PanelVentas(
      color: const Color(0xFFFFF0DB),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFFF8DCB2),
            foregroundColor: ventasOcre,
            child: Icon(Icons.emoji_events_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mejor comprador por volumen',
                  style: TextStyle(
                    color: ventasOcre,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (mejor == null)
                  const Text('Sin compradores con ventas en este período.')
                else ...[
                  Text(
                    mejor.nombre,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: ventasTinta,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text('${formatoNumero(mejor.latas)} latas'),
                      Text(formatoCOP(mejor.monto)),
                      Text(
                        mejor.ventas == 1
                            ? '1 compra'
                            : '${mejor.ventas} compras',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Evolucion extends StatelessWidget {
  const _Evolucion(this.resumen);

  final ResumenVentas resumen;

  @override
  Widget build(BuildContext context) {
    final puntos = resumen.evolucion;
    final maximo = puntos.fold(
      0.0,
      (maximo, punto) => math.max(maximo, punto.monto),
    );
    return PanelVentas(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloVentas(
            resumen.etiquetaEvolucion,
            icono: Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 12),
          if (maximo == 0)
            const Text(
              'Sin ingresos con fecha registrada para graficar.',
              style: TextStyle(color: ventasTenue),
            )
          else
            SizedBox(
              height: 164,
              child: LayoutBuilder(
                builder: (context, espacio) {
                  final anchoGrafica = math.max(140.0, espacio.maxWidth - 42);
                  final paso = math.max(
                    1,
                    (puntos.length * 43 / anchoGrafica).ceil(),
                  );
                  final intervalo = maximo / 3;
                  return Semantics(
                    label: puntos
                        .map(
                          (punto) =>
                              '${punto.etiqueta}: ${formatoCOP(punto.monto)}',
                        )
                        .join(', '),
                    excludeSemantics: true,
                    child: BarChart(
                      BarChartData(
                        minY: 0,
                        maxY: maximo * 1.18,
                        alignment: BarChartAlignment.spaceAround,
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: intervalo,
                          getDrawingHorizontalLine:
                              (_) => const FlLine(
                                color: ventasBorde,
                                strokeWidth: 1,
                              ),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: intervalo,
                              reservedSize: 64,
                              getTitlesWidget:
                                  (valor, _) => Text(
                                    formatoNumero(valor, decimales: 0),
                                    style: const TextStyle(
                                      fontSize: 9,
                                      color: ventasTenue,
                                    ),
                                  ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 23,
                              getTitlesWidget: (valor, _) {
                                final indice = valor.toInt();
                                if (indice < 0 ||
                                    indice >= puntos.length ||
                                    indice % paso != 0) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Text(
                                    puntos[indice].etiqueta,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: ventasTenue,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barTouchData: BarTouchData(
                          touchTooltipData: BarTouchTooltipData(
                            fitInsideHorizontally: true,
                            fitInsideVertically: true,
                            getTooltipColor: (_) => ventasTinta,
                            getTooltipItem:
                                (grupo, _, barra, __) => BarTooltipItem(
                                  '${puntos[grupo.x].etiqueta}\n${formatoCOP(barra.toY)}',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                          ),
                        ),
                        barGroups: [
                          for (final (indice, punto) in puntos.indexed)
                            BarChartGroupData(
                              x: indice,
                              barRods: [
                                BarChartRodData(
                                  toY: punto.monto,
                                  color: ventasVerde,
                                  width: math.min(
                                    24,
                                    anchoGrafica / puntos.length * 0.42,
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(5),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PorTipo extends StatelessWidget {
  const _PorTipo(this.tipos);

  final List<TipoVendido> tipos;

  @override
  Widget build(BuildContext context) {
    final total = tipos.fold(0.0, (total, tipo) => total + tipo.latas);
    const colores = [ventasVerde, ventasOcre, ventasCereza];
    return PanelVentas(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TituloVentas(
            'Ventas por tipo de café',
            icono: Icons.coffee_outlined,
          ),
          const SizedBox(height: 12),
          if (tipos.isEmpty)
            const Text(
              'Sin registros por tipo de café.',
              style: TextStyle(color: ventasTenue),
            ),
          for (final (indice, tipo) in tipos.indexed) ...[
            Wrap(
              spacing: 8,
              runSpacing: 3,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  tipo.tipo,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('${formatoNumero(tipo.latas)} latas'),
              ],
            ),
            const SizedBox(height: 5),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : tipo.latas / total,
                color: colores[indice % colores.length],
                backgroundColor: ventasFondo,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              formatoCOP(tipo.monto),
              style: const TextStyle(color: ventasTenue),
            ),
            if (indice < tipos.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
