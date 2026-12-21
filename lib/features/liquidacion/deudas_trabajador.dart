import 'dart:math' as math;

enum TipoDeuda {
  adelanto('Adelanto de dinero'),
  productos('Cargo por productos');

  const TipoDeuda(this.etiqueta);
  final String etiqueta;
}

const campoCuentaDeudas = 'cuentaDeudas';

class DeudaTrabajador {
  const DeudaTrabajador({
    required this.id,
    required this.tipo,
    required this.concepto,
    required this.fecha,
    required this.montoCentavos,
    required this.saldoCentavos,
  });

  factory DeudaTrabajador.fromMap(Map<String, dynamic> datos) =>
      DeudaTrabajador(
        id: datos['id'] as String,
        tipo: TipoDeuda.values.byName(datos['tipo'] as String),
        concepto: datos['concepto'] as String,
        fecha: DateTime.parse(datos['fecha'] as String),
        montoCentavos: datos['montoCentavos'] as int,
        saldoCentavos: datos['saldoCentavos'] as int,
      );

  final String id;
  final TipoDeuda tipo;
  final String concepto;
  final DateTime fecha;
  final int montoCentavos;
  final int saldoCentavos;

  Map<String, dynamic> toMap() => {
    'id': id,
    'tipo': tipo.name,
    'concepto': concepto,
    'fecha': fecha.toUtc().toIso8601String(),
    'montoCentavos': montoCentavos,
    'saldoCentavos': saldoCentavos,
  };

  DeudaTrabajador conSaldo(int saldo) => DeudaTrabajador(
    id: id,
    tipo: tipo,
    concepto: concepto,
    fecha: fecha,
    montoCentavos: montoCentavos,
    saldoCentavos: saldo,
  );
}

class DescuentoDeuda {
  const DescuentoDeuda(this.deuda, this.centavos);

  factory DescuentoDeuda.fromMap(Map<String, dynamic> datos) => DescuentoDeuda(
    DeudaTrabajador.fromMap(datos),
    datos['descuentoCentavos'] as int,
  );

  final DeudaTrabajador deuda;
  final int centavos;
  int get saldoResultante => deuda.saldoCentavos - centavos;

  Map<String, dynamic> toMap() => {
    ...deuda.toMap(),
    'descuentoCentavos': centavos,
  };
}

class CuentaDeudas {
  const CuentaDeudas(this.revision, this.pendientes);

  factory CuentaDeudas.deTrabajador(Map<String, dynamic>? datos) =>
      CuentaDeudas.fromMap(datos?[campoCuentaDeudas] as Map<String, dynamic>?);

  factory CuentaDeudas.fromMap(Map<String, dynamic>? datos) {
    if (datos == null) return const CuentaDeudas(0, []);
    final pendientes =
        (datos['pendientes'] as List)
            .map(
              (item) => DeudaTrabajador.fromMap(item as Map<String, dynamic>),
            )
            .toList()
          ..sort((a, b) {
            final orden = a.fecha.compareTo(b.fecha);
            return orden != 0 ? orden : a.id.compareTo(b.id);
          });
    return CuentaDeudas(
      datos['revision'] as int,
      List.unmodifiable(pendientes),
    );
  }

  final int revision;
  final List<DeudaTrabajador> pendientes;
  int get saldo =>
      pendientes.fold(0, (suma, deuda) => suma + deuda.saldoCentavos);

  Map<String, dynamic> toMap() => {
    'revision': revision,
    'pendientes': pendientes.map((deuda) => deuda.toMap()).toList(),
  };

  PlanDescuentos calcular(int bruto) {
    var disponible = bruto;
    final descuentos = <DescuentoDeuda>[];
    final restantes = <DeudaTrabajador>[];
    for (final deuda in pendientes) {
      final descuento = math.min(disponible, deuda.saldoCentavos);
      if (descuento > 0) descuentos.add(DescuentoDeuda(deuda, descuento));
      disponible -= descuento;
      final saldo = deuda.saldoCentavos - descuento;
      if (saldo > 0) restantes.add(deuda.conSaldo(saldo));
    }
    return PlanDescuentos(
      bruto,
      disponible,
      descuentos,
      CuentaDeudas(revision + 1, restantes),
    );
  }
}

class PlanDescuentos {
  const PlanDescuentos(this.bruto, this.neto, this.descuentos, this.cuenta);

  final int bruto;
  final int neto;
  final List<DescuentoDeuda> descuentos;
  final CuentaDeudas cuenta;
  int get descontado => bruto - neto;
}
