import 'coffee_photo.dart';
import '../auth/login_screen.dart';
import '../gastos/gastos_finca_screen.dart';
import '../liquidacion/deudas_trabajador_screen.dart';
import '../liquidacion/historial_liquidaciones_screen.dart';
import '../liquidacion/liquidacion.dart' show Liquidacion;
import '../liquidacion/liquidaciones_service.dart';
import '../liquidacion/liquidacion_widgets.dart'
    show MarcoLiquidacion, verdeLiquidacion;
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion_screen.dart';
import 'package:cafeconecta_aplication/features/ventas/ventas_screen.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:cafeconecta_aplication/fincas/finca_service.dart';
import 'package:cafeconecta_aplication/fincas/fincas_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show PointerDeviceKind;
import '../../core/formatos_colombia.dart';
import '../../core/theme/app_theme.dart';
import 'summary_card_photos.dart';
import 'contador_recoleccion.dart';
import 'navegacion_inicio.dart';
import '../sincronizacion/operaciones_finca.dart';
import '../recoleccion/cosecha_model.dart';
import '../recoleccion/cosechas_pendientes_panel.dart';
import '../recoleccion/recoleccion_service.dart';
import '../recoleccion/recoleccion_screen.dart';
import '../recoleccion/ver_recoleccion_screen.dart';
import '../dashboard/estadisticas_screen.dart';
import '../Calendario de actividades/calendario_tareas_screen.dart';
import '../Calendario de actividades/tareas_service.dart';
import 'aviso_tareas_home.dart';
import 'pronostico_home.dart';
import 'pronostico_service.dart';

const _homeBackground = Color(0xFFF5F7F0);
const _homeInk = Color(0xFF20352A);
const _homeGreen = Color(0xFF28613E);
const _homeLeaf = Color(0xFFE7F1E4);
const _homeCherry = Color(0xFFA63340);
const _homeBlush = Color(0xFFF9EAEC);
const _homeMuted = Color(0xFF526458);
const _homeBorder = Color(0xFFDCE7DA);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final _summaryPages = PageController(
    initialPage: 4000,
    viewportFraction: 0.78,
  );
  String _userName = 'Usuario';

  List<FincaModel> _fincas = [];
  FincaModel? _fincaSeleccionada;

  int _totalLotes = 0;
  int _totalTrabajadores = 0;
  String _loteTop = '-';
  double _loteTopKilos = 0;
  double? _totalKilosFinca;
  List<CosechaModel>? _cosechasFinca;
  List<Liquidacion>? _liquidacionesFinca;
  bool _reiniciandoContador = false;
  bool _errorContador = false;
  bool _contadorPendiente = false;
  DateTime? _corteContador;
  Timer? _actualizacionContador;
  late final _servicioLiquidaciones = LiquidacionesService.paraUsuarioActual();
  late final _tareasHome = TareasService().observar();
  final _pronostico = PronosticoService();
  late final RecoleccionService _recoleccion = RecoleccionService.paraSesion(
    _uid,
    alGuardarLocal: () {
      if (mounted) _operaciones?.solicitarAvisos();
    },
    alConfirmar: (id, cosecha) async {
      if (mounted) await _operaciones?.avisarCosechaConfirmada(id, cosecha);
    },
  );
  late final _operaciones =
      kIsWeb
          ? null
          : OperacionesFinca(_uid, _recoleccion.cola, (titulo, mensaje) {
            if (mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('$titulo. $mensaje')));
            }
          });
  late final AppLifecycleListener _ciclo;

  final List<StreamSubscription> _subs = [];
  StreamSubscription? _cosechasSub;
  StreamSubscription? _liquidacionesSub;
  StreamSubscription? _lotesSub;
  StreamSubscription? _trabajadoresSub;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onResume: _sincronizar);
    _sincronizar();
    _cargarNombreUsuario();
    _escucharFincas();
    _subs.add(
      FirebaseFirestore.instance.snapshotsInSync().listen(
        (_) => _actualizarContador(),
        onError: (Object _) {
          if (mounted) _programarContador();
        },
      ),
    );
  }

  void _sincronizar() {
    unawaited(_recoleccion.cola?.sincronizar());
    unawaited(_operaciones?.cola.sincronizar());
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _operaciones?.dispose();
    _recoleccion.cola?.dispose();
    _summaryPages.dispose();
    _actualizacionContador?.cancel();
    for (final s in _subs) s.cancel();
    _cosechasSub?.cancel();
    _liquidacionesSub?.cancel();
    _lotesSub?.cancel();
    _trabajadoresSub?.cancel();
    _pronostico.dispose();
    super.dispose();
  }

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  Future<void> _cargarNombreUsuario() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('usuarios')
              .doc(_uid)
              .get();
      if (doc.exists && mounted) {
        setState(() => _userName = doc.data()?['nombre'] ?? 'Usuario');
      }
    } catch (_) {}
  }

  void _escucharFincas() {
    final sub = FincaService.obtenerFincas().listen((fincas) {
      if (!mounted) return;
      final fincaActual =
          fincas
              .where((finca) => finca.id == _fincaSeleccionada?.id)
              .firstOrNull ??
          fincas.firstOrNull;
      final cambioDeFinca = fincaActual?.id != _fincaSeleccionada?.id;
      setState(() => _fincas = fincas);
      if (cambioDeFinca) {
        _seleccionarFinca(fincaActual);
      } else {
        setState(() {
          _fincaSeleccionada = fincaActual;
          final corte = fincaActual?.reinicioRecoleccion;
          if (corte != null &&
              (_corteContador == null || corte.isAfter(_corteContador!))) {
            _corteContador = corte;
          }
        });
        _programarContador();
      }
    });
    _subs.add(sub);
  }

  void _programarContador() {
    _contadorPendiente = true;
    _actualizacionContador?.cancel();
    _actualizacionContador = Timer(
      const Duration(milliseconds: 180),
      _actualizarContador,
    );
  }

  void _actualizarContador() {
    final pendientes = _cosechasFinca;
    final archivo = _liquidacionesFinca;
    if (!mounted ||
        !_contadorPendiente ||
        pendientes == null ||
        archivo == null) {
      return;
    }
    _actualizacionContador?.cancel();
    _contadorPendiente = false;
    setState(() {
      _totalKilosFinca = calcularKilosRecolectados(
        pendientes: pendientes,
        liquidaciones: archivo,
        corte: _corteContador,
      );
    });
  }

  void _seleccionarFinca(FincaModel? finca) {
    _lotesSub?.cancel();
    _cosechasSub?.cancel();
    _liquidacionesSub?.cancel();
    _trabajadoresSub?.cancel();
    _actualizacionContador?.cancel();

    setState(() {
      _fincaSeleccionada = finca;
      _totalLotes = 0;
      _totalTrabajadores = 0;
      _loteTop = '-';
      _loteTopKilos = 0;
      _totalKilosFinca = null;
      _cosechasFinca = null;
      _liquidacionesFinca = null;
      _corteContador = finca?.reinicioRecoleccion;
      _errorContador = false;
      _contadorPendiente = false;
    });
    final id = finca?.id;
    if (id == null) return;
    _escucharDatosFinca(id);
  }

  void _escucharDatosFinca(String fincaId) {
    final usuario = FirebaseFirestore.instance.collection('usuarios').doc(_uid);
    bool activa() => mounted && _fincaSeleccionada?.id == fincaId;
    void errorContador(Object error) {
      if (activa()) setState(() => _errorContador = true);
    }

    _lotesSub = usuario
        .collection('fincas')
        .doc(fincaId)
        .collection('lotes')
        .snapshots()
        .listen((snap) {
          if (activa()) setState(() => _totalLotes = snap.docs.length);
        });
    _trabajadoresSub = usuario
        .collection('trabajadores')
        .where('fincaId', isEqualTo: fincaId)
        .snapshots()
        .listen((snap) {
          if (activa()) setState(() => _totalTrabajadores = snap.docs.length);
        });

    _cosechasSub = RecoleccionService.obtenerCosechasPorFinca(fincaId).listen((
      cosechas,
    ) {
      if (!activa()) return;
      _cosechasFinca = cosechas;
      _programarContador();

      final kilosPorLote = <String, double>{};
      final nombrePorLote = <String, String>{};
      for (final cosecha in cosechas) {
        if (!cosecha.kilos.isFinite || cosecha.kilos <= 0) continue;
        kilosPorLote[cosecha.loteId] =
            (kilosPorLote[cosecha.loteId] ?? 0) + cosecha.kilos;
        nombrePorLote[cosecha.loteId] ??= cosecha.loteNombre;
      }
      String loteTop = '-';
      double kilosTop = 0;
      for (final lote in kilosPorLote.entries) {
        if (lote.value > kilosTop) {
          kilosTop = lote.value;
          loteTop = nombrePorLote[lote.key] ?? '-';
        }
      }
      setState(() {
        _loteTop = loteTop;
        _loteTopKilos = kilosTop;
      });
    }, onError: errorContador);

    _liquidacionesSub = _servicioLiquidaciones
        ?.historial(fincaId: fincaId)
        .listen((archivo) {
          if (!activa()) return;
          _liquidacionesFinca = archivo;
          _programarContador();
        }, onError: errorContador);
  }

  void _onFincaChanged(FincaModel? finca) {
    if (finca != null && finca.id != _fincaSeleccionada?.id) {
      _seleccionarFinca(finca);
    }
  }

  Future<void> _reiniciarContador() async {
    final finca = _fincaSeleccionada;
    final fincaId = finca?.id;
    if (finca == null || fincaId == null || _reiniciandoContador) return;

    setState(() => _reiniciandoContador = true);
    try {
      final confirmado = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('¿Reiniciar el contador?'),
              content: Text(
                'El total recolectado de ${finca.nombre} empezará de cero y sumará las próximas recolecciones.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Reiniciar'),
                ),
              ],
            ),
      );
      if (confirmado != true || !mounted) return;
      await FincaService.reiniciarContadorRecoleccion(fincaId);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Contador reiniciado.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo reiniciar el contador. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _reiniciandoContador = false);
    }
  }

  Future<void> _abrirPrecioCafe() async {
    final uri = Uri.parse(
      'https://federaciondecafeteros.org/wp-content/uploads/2026/03/precio_cafe.pdf',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir la página de precios'),
            backgroundColor: AppColors.secondary,
          ),
        );
      }
    }
  }

  // ── Páginas ─────────────────────────────────────────────────────────────────

  Widget _getPage(int index) {
    switch (index) {
      case 0:
        return _buildHomeBody();
      case 1:
        return VentasScreen(operaciones: _operaciones);
      case 2:
        return const FincasScreen();
      case 3:
        return RecoleccionScreen(datos: _recoleccion);
      case 4:
        return EstadisticasScreen(fincaInicialId: _fincaSeleccionada?.id);
      default:
        return _buildHomeBody();
    }
  }

  @override
  Widget build(BuildContext context) {
    return NavegacionInicio(
      indice: _currentIndex,
      seleccionar: (i) => setState(() => _currentIndex = i),
      contenido: _getPage(_currentIndex),
    );
  }

  // ── Home body ────────────────────────────────────────────────────────────────

  Widget _buildHomeBody() {
    return Scaffold(
      backgroundColor: _homeBackground,
      drawer: _buildDrawer(),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _homeInk,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'CaféConecta',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildGreetingSection(),
                  const SizedBox(height: 24),
                  _sectionTitle('Resumen de la finca'),
                  const SizedBox(height: 12),
                  _buildSummaryCarousel(),
                  const SizedBox(height: 28),
                  _buildActionButtons(),
                  const SizedBox(height: 28),
                  AvisoTareasHome(tareas: _tareasHome),
                  if (_recoleccion.cola case final cola?)
                    CosechasPendientesPanel(cola: cola),
                  const SizedBox(height: 12),
                  PronosticoHome(servicio: _pronostico),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGreetingSection() {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _homeLeaf,
        border: Border.all(color: _homeBorder),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerRight,
              widthFactor: 0.52,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: MemoryImage(coffeePhoto),
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                  ),
                ),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_homeLeaf, Color(0xE6E7F1E4), Color(0x00E7F1E4)],
                      stops: [0, 0.34, 0.96],
                    ),
                  ),
                ),
              ),
            ),
          ),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 0.67,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hola, $_userName',
                        style: const TextStyle(
                          color: _homeInk,
                          fontSize: 30,
                          height: 1.12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Seleccionar finca',
                        style: TextStyle(
                          color: _homeInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildFincaSelector(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFincaSelector() {
    if (_fincas.isEmpty) {
      return FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: _homeGreen),
        onPressed: () => setState(() => _currentIndex = 2),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Agregar finca'),
      );
    }

    return Semantics(
      label: 'Finca seleccionada',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _homeBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<FincaModel>(
            borderRadius: BorderRadius.circular(14),
            dropdownColor: Colors.white,
            iconEnabledColor: _homeGreen,
            icon: const Icon(Icons.expand_more_rounded),
            value: _fincaSeleccionada,
            isExpanded: true,
            hint: const Text('Selecciona una finca'),
            items: [
              for (final finca in _fincas)
                DropdownMenuItem(
                  value: finca,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        finca.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _homeInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${finca.municipio}, ${finca.departamento}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _homeMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: _onFincaChanged,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCarousel() {
    final cards = [
      _buildInfoCard(
        icon: Icons.scale_outlined,
        photo: totalRecolectadoPhoto,
        title: 'Total recolectado',
        value:
            _totalKilosFinca == null
                ? '—'
                : '${formatoNumero(_totalKilosFinca!)} kg',
        subtitle:
            _errorContador
                ? 'No se pudo cargar el total'
                : _corteContador == null
                ? 'Histórico de la finca'
                : 'Desde el último reinicio',
        accion: IconButton.filledTonal(
          tooltip: 'Reiniciar contador de kilos',
          icon: const Icon(Icons.refresh_rounded),
          onPressed:
              _totalKilosFinca == null || _errorContador || _reiniciandoContador
                  ? null
                  : _reiniciarContador,
        ),
      ),
      _buildInfoCard(
        icon: Icons.grass_outlined,
        photo: lotesActivosPhoto,
        title: 'Lotes activos',
        value: formatoNumero(_totalLotes),
        subtitle: _fincaSeleccionada?.nombre ?? '-',
      ),
      _buildInfoCard(
        icon: Icons.people_outline,
        photo: trabajadoresPhoto,
        title: 'Trabajadores',
        value: formatoNumero(_totalTrabajadores),
        subtitle: 'en esta finca',
      ),
      _buildInfoCard(
        icon: Icons.emoji_events_outlined,
        photo: loteTopPhoto,
        title: 'Lote top',
        value: _loteTop,
        subtitle:
            _loteTopKilos > 0
                ? '${formatoNumero(_loteTopKilos, decimales: 0)} kg total'
                : 'Sin datos',
      ),
    ];

    final scrollBehavior = ScrollConfiguration.of(context);
    final textScale = MediaQuery.textScalerOf(context);
    final cardHeight =
        192.0 + (textScale.scale(13) - 13).clamp(0.0, double.infinity) * 10;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SizedBox(
          height: cardHeight,
          child: PageView.builder(
            controller: _summaryPages,
            allowImplicitScrolling: true,
            scrollBehavior: scrollBehavior.copyWith(
              dragDevices: {
                ...scrollBehavior.dragDevices,
                PointerDeviceKind.mouse,
              },
            ),
            itemBuilder:
                (context, index) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: cards[index % cards.length],
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required Uint8List photo,
    required String title,
    required String value,
    required String subtitle,
    Widget? accion,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 150),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _homeBorder),
        image: DecorationImage(image: MemoryImage(photo), fit: BoxFit.fill),
      ),
      child: Stack(
        children: [
          Row(
            children: [
              Expanded(
                flex: 56,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: const Color(0xFF405432), size: 18),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 24,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(flex: 44),
            ],
          ),
          if (accion != null) Positioned(top: 4, right: 4, child: accion),
        ],
      ),
    );
  }

  void _abrirHistorial() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const VerRecoleccionScreen()));
  }

  void _abrirLiquidaciones() {
    final fincaId = _fincaSeleccionada?.id;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => DefaultTabController(
              length: 2,
              child: MarcoLiquidacion(
                titulo: 'Liquidaciones',
                child: Column(
                  children: [
                    const TabBar(
                      labelColor: verdeLiquidacion,
                      indicatorColor: verdeLiquidacion,
                      tabs: [
                        Tab(text: 'Kilos pendientes'),
                        Tab(text: 'Comprobantes'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          LiquidacionScreen(
                            integrada: true,
                            fincaInicialId: fincaId,
                            operaciones: _operaciones,
                          ),
                          const HistorialLiquidacionesScreen(integrada: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }

  void _abrirDeudasTrabajador() {
    final fincaId = _fincaSeleccionada?.id;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DeudasTrabajadorScreen(fincaId: fincaId),
      ),
    );
  }

  void _abrirHistorialDeudas() {
    final fincaId = _fincaSeleccionada?.id;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => DeudasTrabajadorScreen(verHistorial: true, fincaId: fincaId),
      ),
    );
  }

  void _abrirLiquidarTrabajador() {
    final fincaId = _fincaSeleccionada?.id;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => LiquidacionScreen(
              fincaInicialId: fincaId,
              operaciones: _operaciones,
            ),
      ),
    );
  }

  void _abrirGastosFinca() {
    final fincaId = _fincaSeleccionada?.id;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GastosFincaScreen(fincaInicialId: fincaId),
      ),
    );
  }

  Widget _buildActionButtons() {
    final actions = <(IconData, String, VoidCallback)>[
      (
        Icons.add_rounded,
        'Registrar cosecha',
        () => setState(() => _currentIndex = 3),
      ),
      (Icons.history_rounded, 'Ver recolección', _abrirHistorial),
      (
        Icons.calendar_month_outlined,
        'Calendario de tareas',
        () => Navigator.of(context).push(CalendarioTareasScreen.ruta()),
      ),
      (
        Icons.receipt_long_outlined,
        'Liquidar trabajador',
        _abrirLiquidarTrabajador,
      ),
      (Icons.coffee_outlined, 'Precio del café', _abrirPrecioCafe),
      (Icons.manage_history_outlined, 'Liquidaciones', _abrirLiquidaciones),
      (
        Icons.account_balance_wallet_outlined,
        'Gastos de finca',
        _abrirGastosFinca,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = switch (constraints.maxWidth) {
          >= 1050 => 7,
          >= 820 => 4,
          >= 620 => 3,
          >= 270 => 2,
          _ => 1,
        };
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (index, action) in actions.indexed)
              SizedBox(
                width:
                    index == actions.length - 1 && actions.length % columns == 1
                        ? constraints.maxWidth
                        : width,
                child: Material(
                  color: index == 0 ? _homeGreen : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: index == 0 ? _homeGreen : _homeBorder,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: action.$3,
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color:
                                      index == 2 || index == 4
                                          ? _homeBlush
                                          : _homeLeaf,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  action.$1,
                                  size: 20,
                                  color:
                                      index == 2 || index == 4
                                          ? _homeCherry
                                          : _homeGreen,
                                ),
                              ),
                              Icon(
                                Icons.arrow_outward_rounded,
                                size: 16,
                                color: index == 0 ? Colors.white : _homeMuted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          Text(
                            action.$2,
                            style: TextStyle(
                              color: index == 0 ? Colors.white : _homeInk,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            SizedBox(width: constraints.maxWidth, child: _accesosDeudas()),
          ],
        );
      },
    );
  }

  Widget _accesosDeudas() => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: _homeBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _accionDeudas(
              Icons.account_balance_wallet_outlined,
              'Deudas de trabajador',
              _abrirDeudasTrabajador,
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1, color: _homeBorder),
          Expanded(
            child: _accionDeudas(
              Icons.receipt_long_outlined,
              'Ver deudas',
              _abrirHistorialDeudas,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _accionDeudas(IconData icono, String texto, VoidCallback abrir) =>
      InkWell(
        onTap: abrir,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icono, color: _homeGreen, size: 22),
              const SizedBox(height: 6),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _homeInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(
      letterSpacing: -0.5,
      fontSize: 23,
      fontWeight: FontWeight.w800,
      color: _homeInk,
    ),
  );

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: Colors.white,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: _homeGreen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withOpacity(0.4),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _userName.isNotEmpty ? _userName[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _userName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Caficultor · Colombia',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          _drawerItem(Icons.home_outlined, 'Inicio', () {
            Navigator.pop(context);
            setState(() => _currentIndex = 0);
          }),
          _drawerItem(Icons.landscape_outlined, 'Mis Fincas', () {
            Navigator.pop(context);
            setState(() => _currentIndex = 2);
          }),
          _drawerItem(Icons.shopping_basket_outlined, 'Recolección', () {
            Navigator.pop(context);
            setState(() => _currentIndex = 3);
          }),
          _drawerItem(Icons.bar_chart_outlined, 'Ver recolección', () {
            Navigator.pop(context);
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const VerRecoleccionScreen()),
            );
          }),
          _drawerItem(Icons.sell_outlined, 'Ventas', () {
            Navigator.pop(context);
            setState(() => _currentIndex = 1);
          }),
          _drawerItem(Icons.coffee_outlined, 'Precio del Café', () {
            Navigator.pop(context);
            _abrirPrecioCafe();
          }),
          _drawerItem(Icons.manage_history_outlined, 'Liquidaciones', () {
            Navigator.pop(context);
            _abrirLiquidaciones();
          }),
          _drawerItem(
            Icons.account_balance_wallet_outlined,
            'Deudas de trabajador',
            () {
              Navigator.pop(context);
              _abrirDeudasTrabajador();
            },
          ),
          _drawerItem(Icons.receipt_long_outlined, 'Liquidar trabajador', () {
            Navigator.pop(context);
            _abrirLiquidarTrabajador();
          }),
          const Divider(),
          _drawerItem(Icons.logout, 'Cerrar sesión', () async {
            Navigator.pop(context);
            await FirebaseAuth.instance.signOut();
            if (!mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (_) => false,
            );
          }, color: AppColors.secondary),
        ],
      ),
    );
  }

  ListTile _drawerItem(
    IconData icon,
    String title,
    VoidCallback onTap, {
    Color? color,
  }) {
    return ListTile(
      leading: Icon(icon, color: color ?? _homeGreen, size: 22),
      title: Text(
        title,
        style: TextStyle(color: color ?? _homeInk, fontWeight: FontWeight.w500),
      ),
      onTap: onTap,
    );
  }

  Widget _buildPageWrapper(String title, IconData icon, Color color) {
    return Scaffold(
      backgroundColor: const Color(0xFF10110F),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 72, color: color.withOpacity(0.3)),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Próximamente',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade400),
            ),
          ],
        ),
      ),
    );
  }
}
