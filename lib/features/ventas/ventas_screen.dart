import 'package:flutter/material.dart';

import '../../fincas/finca_model.dart';
import '../../fincas/finca_service.dart';
import '../sincronizacion/estado_operaciones.dart';
import '../sincronizacion/operaciones_finca.dart';
import 'historial_ventas_tab.dart';
import 'registrar_venta_tab.dart';
import 'ventas_service.dart';
import 'ventas_widgets.dart';

class VentasScreen extends StatefulWidget {
  const VentasScreen({super.key, this.operaciones});

  final OperacionesFinca? operaciones;

  @override
  State<VentasScreen> createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  late Stream<List<FincaModel>> _fincas = FincaService.obtenerFincas();

  void _reintentarFincas() =>
      setState(() => _fincas = FincaService.obtenerFincas());

  @override
  Widget build(BuildContext context) {
    final alto =
        (MediaQuery.textScalerOf(context).scale(14) * 2.4 + 8)
            .clamp(44.0, double.infinity)
            .toDouble();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: ventasFondo,
        appBar: AppBar(
          backgroundColor: ventasFondo,
          surfaceTintColor: Colors.transparent,
          foregroundColor: ventasTinta,
          automaticallyImplyLeading: false,
          title: const Text(
            'Ventas de café',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(alto + 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: ventasHoja,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: TabBar(
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: ventasVerde,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    dividerColor: Colors.transparent,
                    labelColor: Colors.white,
                    unselectedLabelColor: ventasVerde,
                    labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    tabs: [
                      _pestana(
                        Icons.add_circle_outline,
                        'Registrar venta',
                        alto,
                      ),
                      _pestana(Icons.analytics_outlined, 'Ver ventas', alto),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.operaciones case final operaciones?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: EstadoOperaciones(
                        operaciones: operaciones,
                        tipo: TipoOperacionFinca.venta,
                      ),
                    ),
                  Expanded(
                    child: StreamBuilder<List<FincaModel>>(
                      stream: _fincas,
                      builder:
                          (context, snapshot) => TabBarView(
                            children: [
                              RegistrarVentaTab(
                                fincas: snapshot,
                                reintentarFincas: _reintentarFincas,
                                guardar:
                                    widget.operaciones?.guardarVenta ??
                                    VentaService.guardarVenta,
                                guardadoLocal: widget.operaciones != null,
                              ),
                              HistorialVentasTab(
                                fincas: snapshot,
                                reintentarFincas: _reintentarFincas,
                              ),
                            ],
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pestana(IconData icono, String etiqueta, double alto) => Tab(
    height: alto,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icono, size: 18),
        const SizedBox(width: 6),
        Flexible(child: Text(etiqueta, textAlign: TextAlign.center)),
      ],
    ),
  );
}
