import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatos_colombia.dart';
import '../../core/formateador_numero_colombia.dart';
import '../../fincas/finca_model.dart';
import 'ventas_model.dart';
import 'ventas_service.dart';
import 'ventas_widgets.dart';

class RegistrarVentaTab extends StatefulWidget {
  const RegistrarVentaTab({
    super.key,
    required this.fincas,
    required this.reintentarFincas,
    this.guardar = VentaService.guardarVenta,
    this.guardadoLocal = false,
  });

  final AsyncSnapshot<List<FincaModel>> fincas;
  final VoidCallback reintentarFincas;
  final Future<void> Function(VentaModel) guardar;
  final bool guardadoLocal;

  @override
  State<RegistrarVentaTab> createState() => _RegistrarVentaTabState();
}

class _RegistrarVentaTabState extends State<RegistrarVentaTab>
    with AutomaticKeepAliveClientMixin {
  final _form = GlobalKey<FormState>();
  final _comprador = TextEditingController();
  final _productos = [_ProductoVenta()];
  String? _fincaId;
  bool _guardando = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(RegistrarVentaTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final fincas = widget.fincas.data;
    if (fincas != null && !fincas.any((finca) => finca.id == _fincaId)) {
      _fincaId = null;
    }
  }

  @override
  void dispose() {
    _comprador.dispose();
    for (final producto in _productos) {
      producto.dispose();
    }
    super.dispose();
  }

  void _quitar(_ProductoVenta producto) {
    FocusScope.of(context).unfocus();
    setState(() => _productos.remove(producto));
    WidgetsBinding.instance.addPostFrameCallback((_) => producto.dispose());
  }

  Future<void> _guardar(FincaModel? finca) async {
    if (_guardando || !_form.currentState!.validate() || finca == null) return;
    FocusScope.of(context).unfocus();
    final venta = VentaModel(
      fincaId: finca.id!,
      fincaNombre: finca.nombre,
      vendedor: _comprador.text.trim(),
      items: [
        for (final producto in _productos)
          ItemVenta(
            tipoCafe: producto.tipo!,
            estadoCafe: producto.estadoCafe!,
            latas: producto.cantidad!,
            precioPorLata: producto.precio!,
          ),
      ],
      totalLatas: _productos.fold(
        0.0,
        (total, producto) => total + producto.cantidad!,
      ),
      totalPagar: _productos.fold(
        0.0,
        (total, producto) => total + producto.subtotal,
      ),
      fecha: DateTime.now(),
    );

    setState(() => _guardando = true);
    try {
      await widget.guardar(venta);
      if (!mounted) return;
      final anteriores = _productos.toList();
      setState(() {
        _fincaId = null;
        _comprador.clear();
        _productos
          ..clear()
          ..add(_ProductoVenta());
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final producto in anteriores) {
          producto.dispose();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.guardadoLocal
                ? 'Venta por ${formatoCOP(venta.totalPagar)} guardada en el teléfono. Pendiente de confirmación.'
                : 'Venta registrada por ${formatoCOP(venta.totalPagar)}.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo registrar la venta. Inténtalo de nuevo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final snapshot = widget.fincas;
    final fincas = snapshot.data ?? [];
    final finca = fincas.where((finca) => finca.id == _fincaId).firstOrNull;
    final tema = Theme.of(context).textTheme;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelVentas(
              color: ventasVerde,
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 24,
                    backgroundColor: ventasHoja,
                    foregroundColor: ventasVerde,
                    child: Icon(Icons.point_of_sale_rounded),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Nueva venta de café',
                      style: tema.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (snapshot.connectionState == ConnectionState.waiting)
              const EstadoVentas(texto: 'Cargando fincas…', cargando: true)
            else if (snapshot.hasError)
              EstadoVentas(
                texto: 'No se pudieron cargar las fincas.',
                reintentar: widget.reintentarFincas,
              )
            else if (fincas.isEmpty)
              const EstadoVentas(
                icono: Icons.landscape_outlined,
                texto: 'Registra una finca para hacer tu primera venta.',
              )
            else
              PanelVentas(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const TituloVentas(
                      'Datos de la venta',
                      icono: Icons.receipt_long_outlined,
                    ),
                    const SizedBox(height: 12),
                    _camposLadoALado(
                      DropdownButtonFormField<String>(
                        key: ValueKey(finca?.id),
                        value: finca?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Finca'),
                        items: [
                          for (final finca in fincas)
                            if (finca.id != null)
                              DropdownMenuItem(
                                value: finca.id,
                                child: Text(
                                  fincaVenta(finca.nombre),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                        ],
                        onChanged:
                            _guardando
                                ? null
                                : (id) => setState(() => _fincaId = id),
                        validator:
                            (id) => id == null ? 'Selecciona una finca' : null,
                      ),
                      TextFormField(
                        controller: _comprador,
                        enabled: !_guardando,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        decoration: const InputDecoration(
                          labelText: 'Nombre del comprador',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator:
                            (valor) =>
                                valor == null || valor.trim().isEmpty
                                    ? 'Ingresa el nombre del comprador'
                                    : null,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            const TituloVentas('Café vendido', icono: Icons.coffee_outlined),
            const SizedBox(height: 10),
            for (final (indice, producto) in _productos.indexed) ...[
              _camposProducto(producto, indice),
              const SizedBox(height: 8),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add),
                onPressed:
                    _guardando
                        ? null
                        : () =>
                            setState(() => _productos.add(_ProductoVenta())),
                label: const Text('Agregar otro tipo de café'),
              ),
            ),
            const SizedBox(height: 14),
            _resumenPago(),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ventasVerde,
                minimumSize: const Size(0, 50),
              ),
              onPressed:
                  _guardando || fincas.isEmpty || snapshot.hasError
                      ? null
                      : () => _guardar(finca),
              icon:
                  _guardando
                      ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.check_rounded),
              label: Text(_guardando ? 'Guardando venta…' : 'Registrar venta'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _camposProducto(_ProductoVenta producto, int indice) => PanelVentas(
    key: ObjectKey(producto),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: TituloVentas('Producto ${indice + 1}')),
            if (_productos.length > 1)
              IconButton(
                tooltip: 'Quitar producto ${indice + 1}',
                onPressed: _guardando ? null : () => _quitar(producto),
                icon: const Icon(Icons.delete_outline, color: ventasCereza),
              ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: producto.tipo,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Tipo de café'),
          items: [
            for (final tipo in tiposCafeVenta)
              DropdownMenuItem(value: tipo, child: Text(tipo)),
          ],
          onChanged:
              _guardando
                  ? null
                  : (tipo) => setState(() => producto.tipo = tipo),
          validator:
              (tipo) => tipo == null ? 'Selecciona el tipo de café' : null,
        ),
        const SizedBox(height: 10),
        _selectorEstadoCafe(producto),
        const SizedBox(height: 10),
        _camposLadoALado(
          _campoNumero(producto.latas, 'Cantidad de latas'),
          _campoNumero(producto.precioPorLata, 'Precio por lata (COP)'),
        ),
        if (producto.subtotal > 0) ...[
          const SizedBox(height: 10),
          Text(
            'Subtotal  ${formatoCOP(producto.subtotal)}',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: ventasVerde,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _selectorEstadoCafe(
    _ProductoVenta producto,
  ) => FormField<EstadoCafeVenta>(
    initialValue: producto.estadoCafe,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    validator:
        (estado) => estado == null ? 'Selecciona el estado del café.' : null,
    builder:
        (campo) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Estado del café',
              style: TextStyle(color: ventasTinta, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final estado in EstadoCafeVenta.values)
                  ChoiceChip(
                    label: Text(estado.etiqueta),
                    avatar: Icon(iconoEstadoCafeVenta(estado), size: 18),
                    selected: campo.value == estado,
                    selectedColor: ventasHoja,
                    onSelected:
                        _guardando
                            ? null
                            : (_) {
                              producto.estadoCafe = estado;
                              campo.didChange(estado);
                            },
                  ),
              ],
            ),
            if (campo.errorText case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  error,
                  style: TextStyle(
                    color: Theme.of(campo.context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
  );

  Widget _campoNumero(TextEditingController controlador, String etiqueta) =>
      TextFormField(
        controller: controlador,
        enabled: !_guardando,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [FormateadorNumeroColombia(maxEnteros: 10)],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: etiqueta),
        validator:
            (valor) =>
                leerNumeroVenta(valor ?? '') == null
                    ? 'Ingresa un número mayor a cero, con hasta dos decimales'
                    : null,
      );

  Widget _camposLadoALado(Widget primero, Widget segundo) => LayoutBuilder(
    builder:
        (context, espacio) =>
            espacio.maxWidth >= 485
                ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: primero),
                    const SizedBox(width: 10),
                    Expanded(child: segundo),
                  ],
                )
                : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [primero, const SizedBox(height: 10), segundo],
                ),
  );

  Widget _resumenPago() {
    final cantidad = _productos.fold(
      0.0,
      (total, producto) => total + (producto.cantidad ?? 0),
    );
    final monto = _productos.fold(
      0.0,
      (total, producto) => total + producto.subtotal,
    );
    return PanelVentas(
      color: ventasHoja,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 6,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Total de la venta',
                style: TextStyle(
                  color: ventasTinta,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${formatoNumero(cantidad)} latas',
                style: const TextStyle(color: ventasTenue),
              ),
            ],
          ),
          Text(
            formatoCOP(monto),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: ventasVerde,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductoVenta {
  final latas = TextEditingController();
  final precioPorLata = TextEditingController();
  String? tipo;
  EstadoCafeVenta? estadoCafe;

  double? get cantidad => leerNumeroVenta(latas.text);
  double? get precio => leerNumeroVenta(precioPorLata.text);
  double get subtotal => (cantidad ?? 0) * (precio ?? 0);

  void dispose() {
    latas.dispose();
    precioPorLata.dispose();
  }
}
