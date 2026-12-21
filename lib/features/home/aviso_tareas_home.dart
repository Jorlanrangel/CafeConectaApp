import 'dart:async';

import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../Calendario de actividades/calendario_tareas_screen.dart';
import '../Calendario de actividades/tarea.dart';

List<Tarea> tareasPorVencer(Iterable<Tarea> tareas, DateTime hoy) {
  final fecha = diaCivil(hoy);
  final manana = fecha.add(const Duration(days: 1));
  return tareas.where((tarea) {
      final vence = diaCivil(tarea.fin);
      return !tarea.completada &&
          !vence.isBefore(fecha) &&
          !vence.isAfter(manana);
    }).toList()
    ..sort((a, b) => a.fin.compareTo(b.fin));
}

class AvisoTareasHome extends StatefulWidget {
  const AvisoTareasHome({super.key, required this.tareas});

  final Stream<List<Tarea>> tareas;

  @override
  State<AvisoTareasHome> createState() => _AvisoTareasHomeState();
}

class _AvisoTareasHomeState extends State<AvisoTareasHome> {
  Timer? _cambioDeDia;

  @override
  void initState() {
    super.initState();
    _programarCambioDeDia();
  }

  void _programarCambioDeDia() {
    final ahora = tz.TZDateTime.now(zonaBogota);
    final manana = tz.TZDateTime(
      zonaBogota,
      ahora.year,
      ahora.month,
      ahora.day + 1,
    );
    _cambioDeDia = Timer(manana.difference(ahora), () {
      setState(() {});
      _programarCambioDeDia();
    });
  }

  @override
  void dispose() {
    _cambioDeDia?.cancel();
    super.dispose();
  }

  void _abrirCalendario([DateTime? fecha]) {
    Navigator.of(
      context,
    ).push(CalendarioTareasScreen.ruta(fechaInicial: fecha));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Tarea>>(
    stream: widget.tareas,
    builder: (context, snapshot) {
      if (!snapshot.hasData || snapshot.hasError) {
        return _TarjetaAviso(
          titulo: 'Tareas pendientes',
          detalle:
              snapshot.hasError
                  ? 'No se pudieron cargar las tareas.'
                  : 'Consultando el calendario…',
          onTap: _abrirCalendario,
        );
      }
      final hoy = hoyBogota();
      final proximas = tareasPorVencer(snapshot.data!, hoy);
      if (proximas.isEmpty) {
        return _TarjetaAviso(
          titulo: 'Sin tareas próximas a vencer',
          detalle: 'Ver calendario de tareas',
          onTap: _abrirCalendario,
        );
      }
      final tarea = proximas.first;
      final plazo = diaCivil(tarea.fin) == hoy ? 'Vence hoy' : 'Vence mañana';
      final adicionales =
          proximas.length == 1
              ? ''
              : ' · ${proximas.length - 1} más por vencer';
      return _PulsoTarea(
        child: _TarjetaAviso(
          titulo: tarea.titulo,
          detalle: '$plazo · ${tarea.finca}$adicionales',
          urgente: true,
          onTap: () => _abrirCalendario(tarea.fin),
        ),
      );
    },
  );
}

class _PulsoTarea extends StatefulWidget {
  const _PulsoTarea({required this.child});

  final Widget child;

  @override
  State<_PulsoTarea> createState() => _PulsoTareaState();
}

class _PulsoTareaState extends State<_PulsoTarea>
    with SingleTickerProviderStateMixin {
  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulso
        ..stop()
        ..value = 0;
    } else if (!_pulso.isAnimating) {
      _pulso.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulso,
    child: widget.child,
    builder: (context, child) {
      final intensidad = Curves.easeInOut.transform(_pulso.value);
      return Transform.scale(scale: 1 + 0.016 * intensidad, child: child);
    },
  );
}

class _TarjetaAviso extends StatelessWidget {
  const _TarjetaAviso({
    required this.titulo,
    required this.detalle,
    required this.onTap,
    this.urgente = false,
  });

  final String titulo;
  final String detalle;
  final VoidCallback onTap;
  final bool urgente;

  @override
  Widget build(BuildContext context) {
    final acento = urgente ? const Color(0xFF873D16) : const Color(0xFF28613E);
    return Material(
      color: urgente ? const Color(0xFFFFF1DA) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: urgente ? const Color(0xFFE6BA76) : const Color(0xFFDCE7DA),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor:
              urgente ? const Color(0xFFFBE2B5) : const Color(0xFFE7F1E4),
          foregroundColor: acento,
          child: Icon(
            urgente
                ? Icons.notifications_active_outlined
                : Icons.event_available_outlined,
          ),
        ),
        title: Text(
          titulo,
          style: TextStyle(color: acento, fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          detalle,
          style: const TextStyle(color: Color(0xFF526458)),
        ),
        trailing: Icon(Icons.chevron_right, color: acento),
        onTap: onTap,
      ),
    );
  }
}
