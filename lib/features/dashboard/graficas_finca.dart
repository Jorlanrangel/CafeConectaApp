import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';
import '../gastos/gasto_finca.dart';
import '../liquidacion/liquidacion_widgets.dart'
    show PanelLiquidacion, tintaLiquidacion, tenueLiquidacion, verdeLiquidacion;
import 'produccion_finca.dart';

const _verde = verdeLiquidacion;
const _ocre = Color(0xFFA95C31);
const _azul = Color(0xFF315F86);
const _rojo = Color(0xFFA33848);

String etiquetaPunto(DateTime fecha, EscalaFinca escala) {
  final mes = mesesGastos[fecha.month - 1].substring(0, 3);
  return switch (escala) {
    EscalaFinca.dia => '${fecha.day} $mes',
    EscalaFinca.mes => '$mes ${fecha.year}',
    EscalaFinca.anio => '${fecha.year}',
  };
}

enum SerieFinca {
  cosecha('Producción', Icons.scale_outlined),
  flujo('Ingresos y costos', Icons.compare_arrows_rounded),
  resultado('Resultado acumulado', Icons.trending_up_rounded);

  const SerieFinca(this.etiqueta, this.icono);
  final String etiqueta;
  final IconData icono;
}

class EvolucionFinca extends StatefulWidget {
  const EvolucionFinca({super.key, required this.resumen});
  final ResumenProduccionFinca resumen;

  @override
  State<EvolucionFinca> createState() => _EvolucionFincaState();
}

class _EvolucionFincaState extends State<EvolucionFinca> {
  SerieFinca _tipo = SerieFinca.cosecha;
  int? _indice;

  @override
  void didUpdateWidget(covariant EvolucionFinca oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resumen.serie.first.fecha !=
            widget.resumen.serie.first.fecha ||
        oldWidget.resumen.escala != widget.resumen.escala) {
      _indice = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final resumen = widget.resumen;
    final puntos = resumen.serie;
    final indice = math.min(_indice ?? puntos.length - 1, puntos.length - 1);
    var acumulado = 0;
    final curvas = switch (_tipo) {
      SerieFinca.cosecha => [
        (
          nombre: 'Kilos',
          color: _verde,
          valores: [for (final p in puntos) p.kilos],
        ),
      ],
      SerieFinca.flujo => [
        (
          nombre: 'Ingresos',
          color: _verde,
          valores: [for (final p in puntos) p.ingresos / 100],
        ),
        (
          nombre: 'Costos',
          color: _ocre,
          valores: [for (final p in puntos) p.costos / 100],
        ),
      ],
      SerieFinca.resultado => [
        (
          nombre: 'Resultado',
          color: _azul,
          valores: [for (final p in puntos) (acumulado += p.resultado) / 100],
        ),
      ],
    };
    final etiquetas = [
      for (final punto in puntos) etiquetaPunto(punto.fecha, resumen.escala),
    ];
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Evolución de la finca',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: tintaLiquidacion,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            children: [
              for (final serie in SerieFinca.values)
                ChoiceChip(
                  label: Text(serie.etiqueta),
                  selected: _tipo == serie,
                  onSelected: (_) => setState(() => _tipo = serie),
                ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, espacio) {
              void elegir(double x) {
                final ancho = math.max(
                  1.0,
                  espacio.maxWidth - _PintorCurvas.margenIzq - 9,
                );
                final proporcion = ((x - _PintorCurvas.margenIzq) / ancho)
                    .clamp(0.0, 1.0);
                setState(
                  () => _indice = (proporcion * (puntos.length - 1)).round(),
                );
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (detalle) => elegir(detalle.localPosition.dx),
                onHorizontalDragUpdate:
                    (detalle) => elegir(detalle.localPosition.dx),
                child: SizedBox(
                  height: 196,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _PintorCurvas(
                      curvas,
                      etiquetas,
                      indice,
                      _tipo == SerieFinca.cosecha,
                    ),
                  ),
                ),
              );
            },
          ),
          const Divider(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  etiquetas[indice],
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: tintaLiquidacion,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Punto anterior',
                onPressed:
                    indice == 0
                        ? null
                        : () => setState(() => _indice = indice - 1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Punto siguiente',
                onPressed:
                    indice == puntos.length - 1
                        ? null
                        : () => setState(() => _indice = indice + 1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Wrap(
            spacing: 15,
            runSpacing: 5,
            children: [
              for (final curva in curvas)
                Text(
                  '${curva.nombre}  ${_tipo == SerieFinca.cosecha ? '${formatoNumero(curva.valores[indice])} kg' : formatoCOP(curva.valores[indice])}',
                  style: TextStyle(
                    color: curva.color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

typedef _Curva = ({String nombre, Color color, List<double> valores});

class _PintorCurvas extends CustomPainter {
  const _PintorCurvas(this.curvas, this.etiquetas, this.indice, this.kilos);
  static const margenIzq = 60.0;
  final List<_Curva> curvas;
  final List<String> etiquetas;
  final int indice;
  final bool kilos;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(margenIzq, 10, size.width - 9, size.height - 24);
    if (rect.width <= 0 || rect.height <= 0) return;
    final valores = curvas.expand((c) => c.valores);
    final minimo = valores.fold(0.0, math.min);
    final maximo = valores.fold(0.0, math.max);
    final amplitud = maximo - minimo;
    final limite = amplitud == 0 ? 1.0 : amplitud * 1.13;
    double y(double valor) =>
        rect.bottom - (valor - minimo) / limite * rect.height;
    double x(int i) =>
        etiquetas.length == 1
            ? rect.center.dx
            : rect.left + rect.width * i / (etiquetas.length - 1);
    for (var i = 0; i < 4; i++) {
      final valor = minimo + limite * i / 3;
      final pos = y(valor);
      canvas.drawLine(
        Offset(rect.left, pos),
        Offset(rect.right, pos),
        Paint()..color = const Color(0xFFE6EDE7),
      );
      _texto(
        canvas,
        kilos ? formatoNumero(valor, decimales: 1) : formatoCOP(valor.round()),
        Offset(rect.left - 6, pos - 6),
        derecha: true,
      );
    }
    if (minimo < 0 && maximo > 0) {
      canvas.drawLine(
        Offset(rect.left, y(0)),
        Offset(rect.right, y(0)),
        Paint()..color = const Color(0xFF99AEA5),
      );
    }
    for (final i in {0, etiquetas.length ~/ 2, etiquetas.length - 1}) {
      _texto(
        canvas,
        etiquetas[i],
        Offset(x(i), rect.bottom + 8),
        derecha: i == etiquetas.length - 1 && i > 0,
      );
    }
    for (final curva in curvas) {
      final puntos = [
        for (final (i, valor) in curva.valores.indexed) Offset(x(i), y(valor)),
      ];
      final linea = Path()..moveTo(puntos.first.dx, puntos.first.dy);
      for (final punto in puntos.skip(1)) {
        linea.lineTo(punto.dx, punto.dy);
      }
      if (curvas.length == 1) {
        final area =
            Path.from(linea)
              ..lineTo(puntos.last.dx, y(0))
              ..lineTo(puntos.first.dx, y(0))
              ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                curva.color.withValues(alpha: .23),
                curva.color.withValues(alpha: .04),
              ],
            ).createShader(rect),
        );
      }
      canvas.drawPath(
        linea,
        Paint()
          ..color = curva.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.drawLine(
      Offset(x(indice), rect.top),
      Offset(x(indice), rect.bottom),
      Paint()..color = const Color(0xFF9CAFA5),
    );
    for (final curva in curvas) {
      final centro = Offset(x(indice), y(curva.valores[indice]));
      canvas.drawCircle(centro, 5, Paint()..color = Colors.white);
      canvas.drawCircle(centro, 3.6, Paint()..color = curva.color);
    }
  }

  void _texto(
    Canvas canvas,
    String texto,
    Offset posicion, {
    bool derecha = false,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: texto,
        style: const TextStyle(color: tenueLiquidacion, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(
      canvas,
      Offset(derecha ? posicion.dx - p.width : posicion.dx, posicion.dy),
    );
    p.dispose();
  }

  @override
  bool shouldRepaint(covariant _PintorCurvas oldDelegate) => true;
}

class MapaCostosFinca extends StatefulWidget {
  const MapaCostosFinca({super.key, required this.costos});
  final Map<CategoriaGasto, int> costos;
  @override
  State<MapaCostosFinca> createState() => _MapaCostosFincaState();
}

class _MapaCostosFincaState extends State<MapaCostosFinca> {
  static const _colores = [
    _verde,
    _ocre,
    _azul,
    _rojo,
    Color(0xFF66612E),
    Color(0xFF665275),
    Color(0xFF2F6E70),
  ];
  CategoriaGasto? _elegida;

  @override
  Widget build(BuildContext context) {
    final items =
        widget.costos.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final total = items.fold(0, (suma, item) => suma + item.value);
    final elegida = items.where((item) => item.key == _elegida).firstOrNull;
    Color color(CategoriaGasto c) => _colores[c.index];
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Distribución de costos',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: tintaLiquidacion,
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Text('Todavía no hay costos registrados para este periodo.')
          else ...[
            const Text(
              'El tamaño de cada bloque representa su parte del gasto.',
              style: TextStyle(color: tenueLiquidacion),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, espacio) {
                final zonas = _dividir(
                  items,
                  Offset.zero & Size(espacio.maxWidth, 148),
                );
                return SizedBox(
                  height: 148,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      children: [
                        for (final (item, zona) in zonas)
                          Positioned.fromRect(
                            rect: zona,
                            child: Material(
                              color: color(item.key),
                              child: InkWell(
                                onTap:
                                    () => setState(() => _elegida = item.key),
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: Colors.white,
                                      width: item.key == _elegida ? 2 : .7,
                                    ),
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  alignment: Alignment.centerLeft,
                                  child:
                                      zona.width >= 75 && zona.height >= 30
                                          ? Text(
                                            item.key.etiqueta,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                            ),
                                          )
                                          : null,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            if (elegida != null)
              Text(
                '${elegida.key.etiqueta} · ${formatoCOP(elegida.value / 100)} · ${formatoNumero(elegida.value * 100 / total, decimales: 1)} %',
                style: TextStyle(
                  color: color(elegida.key),
                  fontWeight: FontWeight.w800,
                ),
              ),
            Wrap(
              spacing: 7,
              runSpacing: 2,
              children: [
                for (final item in items)
                  ChoiceChip(
                    avatar: Icon(
                      Icons.circle,
                      color: color(item.key),
                      size: 13,
                    ),
                    selected: item.key == _elegida,
                    label: Text(item.key.etiqueta),
                    onSelected:
                        (valor) =>
                            setState(() => _elegida = valor ? item.key : null),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

List<(MapEntry<CategoriaGasto, int>, Rect)> _dividir(
  List<MapEntry<CategoriaGasto, int>> items,
  Rect zona,
) {
  if (items.length == 1) return [(items.single, zona)];
  final total = items.fold(0, (suma, item) => suma + item.value);
  var corte = 1;
  var parcial = items.first.value;
  while (corte < items.length - 1 &&
      parcial + items[corte].value <= total / 2) {
    parcial += items[corte++].value;
  }
  final f = parcial / total;
  final cortaAncho = zona.width >= zona.height;
  final x = cortaAncho ? zona.left + zona.width * f : zona.right;
  final y = cortaAncho ? zona.bottom : zona.top + zona.height * f;
  return [
    ..._dividir(
      items.sublist(0, corte),
      Rect.fromLTRB(zona.left, zona.top, x, y),
    ),
    ..._dividir(
      items.sublist(corte),
      Rect.fromLTRB(
        cortaAncho ? x : zona.left,
        cortaAncho ? zona.top : y,
        zona.right,
        zona.bottom,
      ),
    ),
  ];
}
