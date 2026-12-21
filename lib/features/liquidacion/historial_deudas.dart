import 'deudas_trabajador.dart';
import 'liquidacion.dart';

typedef AbonoDeuda = ({DateTime? fecha, int centavos});

class DeudaEnHistorial {
  const DeudaEnHistorial(this.deuda, this.abonos);

  final DeudaTrabajador deuda;
  final List<AbonoDeuda> abonos;
  int get pagadoCentavos => deuda.montoCentavos - deuda.saldoCentavos;
}

List<DeudaEnHistorial> historialDeudasTrabajador(
  CuentaDeudas cuenta,
  Iterable<Liquidacion> liquidaciones,
) {
  final deudas = {for (final deuda in cuenta.pendientes) deuda.id: deuda};
  final abonos = <String, List<AbonoDeuda>>{};
  for (final liquidacion in liquidaciones) {
    for (final descuento in liquidacion.descuentos) {
      final deuda = descuento.deuda;
      final saldo = descuento.saldoResultante;
      final actual = deudas[deuda.id];
      if (actual == null || saldo < actual.saldoCentavos) {
        deudas[deuda.id] = deuda.conSaldo(saldo);
      }
      (abonos[deuda.id] ??= []).add((
        fecha: liquidacion.fecha,
        centavos: descuento.centavos,
      ));
    }
  }
  return [
    for (final deuda in deudas.values)
      DeudaEnHistorial(
        deuda,
        (abonos[deuda.id] ?? [])
          ..sort((a, b) => compararFechas(a.fecha, b.fecha)),
      ),
  ]..sort((a, b) => b.deuda.fecha.compareTo(a.deuda.fecha));
}
