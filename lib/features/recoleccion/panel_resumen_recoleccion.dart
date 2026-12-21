import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/formatos_colombia.dart';
import '../Calendario de actividades/tarea.dart' show zonaBogota;
import 'cosecha_model.dart';
import 'recoleccion_widgets.dart';
import 'resumen_recoleccion.dart';

const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

DateTime? fechaCosechaBogota(DateTime? fecha) =>
    fecha == null ? null : tz.TZDateTime.from(fecha, zonaBogota);

String fechaRecoleccion(DateTime? fecha) {
  final local = fechaCosechaBogota(fecha);
  return local == null
      ? 'Sin fecha registrada'
      : '${local.day} ${_meses[local.month - 1]} ${local.year}';
}

String kilosRecoleccion(double? kilos) =>
    kilos == null ? 'Peso no registrado' : '${formatoNumero(kilos)} kg';

String nombreFincaRecoleccion(String finca) =>
    finca.trim().isEmpty ? 'Finca sin nombre' : finca;

String nombreLoteRecoleccion(String lote) =>
    lote.trim().isEmpty ? 'Lote sin nombre' : lote;

class TarjetaTrabajadorPendiente extends StatelessWidget {
  const TarjetaTrabajadorPendiente({
    super.key,
    required this.trabajador,
    required this.abierto,
    required this.alTocar,
  });

  final RecoleccionPendienteTrabajador trabajador;
  final bool abierto;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Material(
    color: abierto ? recoleccionHoja : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: abierto ? recoleccionVerde : recoleccionBorde),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      onTap: alTocar,
      leading: const CircleAvatar(
        backgroundColor: recoleccionHoja,
        foregroundColor: recoleccionVerde,
        child: Icon(Icons.person_outline),
      ),
      title: Text(
        nombreTrabajadorRecoleccion(trabajador.nombre),
        style: const TextStyle(
          color: recoleccionTinta,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        trabajador.registros.length == 1
            ? '1 recolección pendiente'
            : '${formatoNumero(trabajador.registros.length)} recolecciones pendientes',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: abierto ? Colors.white : recoleccionHoja,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Text(
                trabajador.kilos > 0
                    ? kilosRecoleccion(trabajador.kilos)
                    : 'Sin peso',
                style: const TextStyle(
                  color: recoleccionVerde,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            abierto ? Icons.expand_less : Icons.expand_more,
            color: recoleccionVerde,
          ),
        ],
      ),
    ),
  );
}

class TarjetaCosechaPendiente extends StatelessWidget {
  const TarjetaCosechaPendiente({
    super.key,
    required this.registro,
    required this.alTocar,
    this.alEliminar,
  });

  final CosechaModel registro;
  final VoidCallback alTocar;
  final VoidCallback? alEliminar;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: recoleccionBorde),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      onTap: alTocar,
      leading: const Icon(
        Icons.shopping_basket_outlined,
        color: recoleccionVerde,
      ),
      title: Text(nombreLoteRecoleccion(registro.loteNombre)),
      subtitle: Text(
        '${nombreFincaRecoleccion(registro.fincaNombre)} · ${fechaRecoleccion(registro.fecha)}\n'
        '${kilosRecoleccion(pesoPendiente(registro))}',
      ),
      trailing:
          registro.id == null
              ? const Icon(Icons.chevron_right, color: recoleccionVerde)
              : PopupMenuButton<bool>(
                tooltip: 'Opciones del registro',
                enabled: alEliminar != null,
                onSelected: (_) => alEliminar?.call(),
                itemBuilder:
                    (_) => const [
                      PopupMenuItem(
                        value: true,
                        child: Text('Eliminar registro'),
                      ),
                    ],
              ),
    ),
  );
}
