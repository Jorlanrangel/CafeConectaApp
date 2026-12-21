import 'package:flutter/material.dart';

import 'deudas_trabajador.dart';
import 'historial_deudas.dart';
import 'liquidacion_widgets.dart';

class HistorialDeudasTrabajador extends StatelessWidget {
  const HistorialDeudasTrabajador({super.key, required this.historial});

  final List<DeudaEnHistorial> historial;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TotalLiquidacion(
        etiqueta: 'Saldo pendiente',
        valor: formatoCOP(
          historial.fold(0, (suma, fila) => suma + fila.deuda.saldoCentavos) /
              100,
        ),
        icono: Icons.account_balance_wallet_outlined,
      ),
      const SizedBox(height: 18),
      Text(
        'Historial de deudas',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: tintaLiquidacion,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 8),
      if (historial.isEmpty)
        const EstadoPanelLiquidacion(
          texto: 'Este trabajador aún no tiene deudas registradas.',
        )
      else
        for (final fila in historial)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _TarjetaDeuda(fila),
          ),
    ],
  );
}

class _TarjetaDeuda extends StatelessWidget {
  const _TarjetaDeuda(this.fila);

  final DeudaEnHistorial fila;

  @override
  Widget build(BuildContext context) {
    final deuda = fila.deuda;
    final estado =
        deuda.saldoCentavos == 0
            ? 'Pagada'
            : fila.pagadoCentavos > 0
            ? 'Abonada'
            : 'Pendiente';
    return PanelLiquidacion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: claroLiquidacion,
                foregroundColor: verdeLiquidacion,
                child: Icon(
                  deuda.tipo == TipoDeuda.adelanto
                      ? Icons.payments_outlined
                      : Icons.shopping_bag_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  deuda.tipo.etiqueta,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: tintaLiquidacion,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Chip(
                label: Text(estado),
                backgroundColor:
                    deuda.saldoCentavos == 0
                        ? claroLiquidacion
                        : fondoLiquidacion,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (deuda.concepto.isNotEmpty) Text(deuda.concepto),
          Text(
            fechaLiquidacion(deuda.fecha),
            style: const TextStyle(color: tenueLiquidacion),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _importe('Valor original', deuda.montoCentavos),
              _importe('Descontado', fila.pagadoCentavos),
              _importe('Saldo', deuda.saldoCentavos),
            ],
          ),
          if (fila.abonos.isNotEmpty) ...[
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Descuentos en liquidaciones'),
              children: [
                for (final abono in fila.abonos)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(fechaLiquidacion(abono.fecha)),
                    trailing: Text(formatoCOP(abono.centavos / 100)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _importe(String etiqueta, int centavos) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(etiqueta, style: const TextStyle(color: tenueLiquidacion)),
      Text(
        formatoCOP(centavos / 100),
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: verdeLiquidacion,
        ),
      ),
    ],
  );
}
