import 'package:flutter/material.dart';

import '../../core/formatos_colombia.dart';

import '../recoleccion/trabajador_model.dart';
import 'liquidacion.dart';
import 'liquidacion_widgets.dart';

class KilosPendientesTrabajador {
  KilosPendientesTrabajador(this.trabajador, this.registros)
    : kilos = registros
          .where((cosecha) => cosecha.liquidable)
          .fold(0.0, (suma, cosecha) => suma + cosecha.kilos!);

  final TrabajadorModel trabajador;
  final List<RecoleccionLiquidacion> registros;
  final double kilos;
}

List<KilosPendientesTrabajador> resumirKilosPendientes(
  List<TrabajadorModel> trabajadores,
  Map<String, List<RecoleccionLiquidacion>> registros,
) =>
    [
        for (final trabajador in trabajadores)
          KilosPendientesTrabajador(trabajador, registros[trabajador.id] ?? []),
      ].where((fila) => fila.kilos > 0).toList()
      ..sort((a, b) {
        final orden = b.kilos.compareTo(a.kilos);
        return orden != 0
            ? orden
            : normalizarBusqueda(
              a.trabajador.nombre,
            ).compareTo(normalizarBusqueda(b.trabajador.nombre));
      });

class HistorialPendienteTrabajadores extends StatefulWidget {
  const HistorialPendienteTrabajadores({
    super.key,
    required this.trabajadores,
    required this.alSeleccionar,
  });

  final List<KilosPendientesTrabajador> trabajadores;
  final ValueChanged<KilosPendientesTrabajador>? alSeleccionar;

  @override
  State<HistorialPendienteTrabajadores> createState() =>
      _HistorialPendienteTrabajadoresState();
}

class _HistorialPendienteTrabajadoresState
    extends State<HistorialPendienteTrabajadores> {
  final _buscador = TextEditingController();
  String _consulta = '';

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trabajadores = widget.trabajadores;
    final kilos = trabajadores.fold(0.0, (suma, fila) => suma + fila.kilos);
    final resultados =
        trabajadores
            .where(
              (fila) => normalizarBusqueda(
                fila.trabajador.nombre,
              ).contains(_consulta),
            )
            .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TotalLiquidacion(
          etiqueta: 'Kilos pendientes de la finca',
          valor: formatoKilos(kilos),
          detalle:
              trabajadores.length == 1
                  ? '1 trabajador por liquidar'
                  : '${formatoNumero(trabajadores.length)} trabajadores por liquidar',
          icono: Icons.scale_outlined,
        ),
        const SizedBox(height: 18),
        Text(
          'Historial por trabajador',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: tintaLiquidacion,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        if (trabajadores.isEmpty)
          const EstadoPanelLiquidacion(
            icono: Icons.task_alt,
            texto: 'Esta finca está al día con las recolecciones.',
          )
        else ...[
          TextField(
            controller: _buscador,
            onChanged:
                (texto) =>
                    setState(() => _consulta = normalizarBusqueda(texto)),
            decoration: InputDecoration(
              labelText: 'Buscar trabajador',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              suffixIcon:
                  _consulta.isEmpty
                      ? null
                      : IconButton(
                        tooltip: 'Borrar búsqueda',
                        icon: const Icon(Icons.close),
                        onPressed:
                            () => setState(() {
                              _buscador.clear();
                              _consulta = '';
                            }),
                      ),
            ),
          ),
          const SizedBox(height: 10),
          if (resultados.isEmpty)
            const EstadoPanelLiquidacion(
              texto: 'No encontramos trabajadores pendientes con ese nombre.',
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 430),
              child: ListView.separated(
                primary: false,
                shrinkWrap: true,
                itemCount: resultados.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, indice) {
                  final fila = resultados[indice];
                  final cantidad =
                      fila.registros
                          .where((cosecha) => cosecha.liquidable)
                          .length;
                  return PanelLiquidacion(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: claroLiquidacion,
                        foregroundColor: verdeLiquidacion,
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(
                        nombreTrabajador(fila.trabajador.nombre),
                        style: const TextStyle(
                          color: tintaLiquidacion,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        cantidad == 1
                            ? '1 recolección pendiente'
                            : '${formatoNumero(cantidad)} recolecciones pendientes',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: claroLiquidacion,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              formatoKilos(fila.kilos),
                              style: const TextStyle(
                                color: verdeLiquidacion,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: verdeLiquidacion,
                          ),
                        ],
                      ),
                      onTap:
                          widget.alSeleccionar == null
                              ? null
                              : () => widget.alSeleccionar!(fila),
                    ),
                  );
                },
              ),
            ),
        ],
      ],
    );
  }
}
