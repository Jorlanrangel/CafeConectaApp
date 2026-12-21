import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatos_colombia.dart';
import '../../fincas/finca_model.dart';
import 'recoleccion_service.dart';
import 'recoleccion_widgets.dart';
import 'trabajador_model.dart';

class AgregarTrabajadorDialogo extends StatefulWidget {
  const AgregarTrabajadorDialogo({
    super.key,
    required this.fincas,
    required this.fincaInicial,
    required this.datos,
  });

  final List<FincaModel> fincas;
  final String? fincaInicial;
  final RecoleccionService datos;

  @override
  State<AgregarTrabajadorDialogo> createState() =>
      _AgregarTrabajadorDialogoState();
}

class _AgregarTrabajadorDialogoState extends State<AgregarTrabajadorDialogo> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  late String? _fincaId = widget.fincaInicial;
  String? _error;
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_formulario.currentState!.validate()) return;
    final finca = widget.fincas.firstWhere((finca) => finca.id == _fincaId);
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final trabajador = await widget.datos.guardarTrabajador(
        TrabajadorModel(
          nombre: _nombre.text.trim(),
          fincaId: finca.id!,
          fincaNombre: finca.nombre,
          creadoEn: DateTime.now(),
        ),
      );
      if (mounted) Navigator.pop(context, trabajador);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeRecoleccion(
          error,
          'No se pudo agregar el trabajador. Inténtalo de nuevo.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_guardando,
    child: AlertDialog(
      icon: const Icon(Icons.person_add_outlined, color: recoleccionVerde),
      title: const Text('Agregar trabajador'),
      scrollable: true,
      content: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              enabled: !_guardando,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              decoration: const InputDecoration(
                labelText: 'Nombre completo',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator:
                  (texto) =>
                      texto == null || texto.trim().isEmpty
                          ? 'Ingresa el nombre'
                          : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _fincaId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Finca'),
              items: [
                for (final finca in widget.fincas)
                  DropdownMenuItem(
                    value: finca.id,
                    child: Text(finca.nombre, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged:
                  _guardando ? null : (id) => setState(() => _fincaId = id),
              validator: (id) => id == null ? 'Selecciona una finca' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: recoleccionRojo)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: recoleccionVerde),
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar trabajador'),
        ),
      ],
    ),
  );
}

class EliminarTrabajadorDialogo extends StatefulWidget {
  const EliminarTrabajadorDialogo({
    super.key,
    required this.trabajador,
    required this.datos,
  });

  final TrabajadorModel trabajador;
  final RecoleccionService datos;

  @override
  State<EliminarTrabajadorDialogo> createState() =>
      _EliminarTrabajadorDialogoState();
}

class _EliminarTrabajadorDialogoState extends State<EliminarTrabajadorDialogo> {
  late Future<PendientesTrabajador> _consulta = _consultar();

  Future<PendientesTrabajador> _consultar() =>
      widget.datos.consultarPendientes(widget.trabajador.id!);

  @override
  Widget build(BuildContext context) => FutureBuilder<PendientesTrabajador>(
    future: _consulta,
    builder: (context, snapshot) {
      final cargando = snapshot.connectionState != ConnectionState.done;
      final pendientes = cargando ? null : snapshot.data;
      final tieneRegistros = (pendientes?.registros ?? 0) > 0;
      final nombre = nombreTrabajadorRecoleccion(widget.trabajador.nombre);
      return AlertDialog(
        icon: Icon(
          tieneRegistros
              ? Icons.warning_amber_rounded
              : Icons.person_remove_outlined,
          color: recoleccionRojo,
        ),
        title: Text(
          tieneRegistros
              ? 'Revisa los kilos pendientes'
              : 'Eliminar trabajador',
        ),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (cargando)
              const EstadoRecoleccion(
                'Consultando los kilos pendientes…',
                cargando: true,
              )
            else if (snapshot.hasError)
              EstadoRecoleccion(
                mensajeRecoleccion(
                  snapshot.error!,
                  'No se pudo verificar el saldo. Revisa tu conexión e inténtalo de nuevo.',
                ),
                reintentar: () => setState(() => _consulta = _consultar()),
              )
            else if (pendientes != null && tieneRegistros) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0DA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatoNumero(pendientes.kilos)} kg pendientes de liquidar',
                      style: const TextStyle(
                        color: Color(0xFF80501B),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${formatoNumero(pendientes.registros)} registros de recolección',
                    ),
                    if (pendientes.hayPesosDesconocidos)
                      const Text(
                        'Algunos registros tienen el peso sin identificar.',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Si eliminas al trabajador, se borrarán esos registros pendientes. Puedes cancelar para liquidarlos primero.',
              ),
            ] else
              const Text(
                'No tiene recolecciones pendientes de liquidar. ¿Quieres eliminarlo de la finca?',
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: recoleccionRojo),
            onPressed:
                pendientes == null
                    ? null
                    : () => Navigator.pop(context, pendientes),
            child: Text(
              tieneRegistros
                  ? 'Eliminar de todos modos'
                  : 'Eliminar trabajador',
            ),
          ),
        ],
      );
    },
  );
}
