import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'pronostico_service.dart';

const _verde = Color(0xFF28613E);
const _tinta = Color(0xFF20352A);
const _suave = Color(0xFF526458);
const _fondo = Color(0xFFF1F6EE);
const _borde = Color(0xFFDCE7DA);
const _dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

class PronosticoHome extends StatefulWidget {
  const PronosticoHome({super.key, required this.servicio});

  final PronosticoService servicio;

  @override
  State<PronosticoHome> createState() => _PronosticoHomeState();
}

class _PronosticoHomeState extends State<PronosticoHome> {
  List<DiaPronostico>? _pronostico;
  bool _cargando = false;
  String _mensaje =
      'Usa tu ubicación aproximada para ver el pronóstico de tu zona.';
  String _accion = 'Usar mi ubicación';

  @override
  void initState() {
    super.initState();
    _cargar(pedirPermiso: false);
  }

  Future<void> _cargar({required bool pedirPermiso}) async {
    if (_cargando) return;
    setState(() {
      _cargando = true;
      _pronostico = null;
    });
    var consultandoApi = false;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _mensaje =
            'Activa la ubicación del dispositivo para consultar el pronóstico.';
        _accion = 'Reintentar';
        return;
      }
      if (!mounted) return;
      var permiso = await Geolocator.checkPermission();
      if (!mounted) return;
      if (permiso == LocationPermission.denied && pedirPermiso && !kIsWeb) {
        permiso = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (permiso == LocationPermission.deniedForever) {
        _mensaje =
            'Habilita el permiso de ubicación para CaféConecta en la configuración del dispositivo o del navegador.';
        _accion = 'Reintentar';
        return;
      }
      // En web, el navegador puede pedir permiso al obtener la ubicación.
      if (permiso == LocationPermission.denied && (!kIsWeb || !pedirPermiso)) {
        _mensaje =
            pedirPermiso
                ? 'Concede el permiso de ubicación para consultar el pronóstico.'
                : 'Usa tu ubicación aproximada para ver el pronóstico de tu zona.';
        _accion = 'Usar mi ubicación';
        return;
      }
      final ubicacion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 16),
        ),
      );
      if (!mounted) return;
      consultandoApi = true;
      _pronostico = await widget.servicio.consultar(
        ubicacion.latitude,
        ubicacion.longitude,
      );
    } on LocationServiceDisabledException {
      _mensaje =
          'Activa la ubicación del dispositivo para consultar el pronóstico.';
      _accion = 'Reintentar';
    } on PermissionDeniedException {
      _mensaje =
          'Permite el acceso a la ubicación en el dispositivo o navegador y vuelve a intentarlo.';
      _accion = 'Reintentar';
    } on TimeoutException {
      _mensaje =
          consultandoApi
              ? 'El servicio del tiempo tardó demasiado. Inténtalo de nuevo.'
              : 'No se pudo obtener tu ubicación a tiempo. Inténtalo de nuevo.';
      _accion = 'Reintentar';
    } on MissingPluginException {
      _mensaje = 'La ubicación no está disponible en este dispositivo.';
      _accion = 'Reintentar';
    } catch (_) {
      _mensaje =
          consultandoApi
              ? 'No se pudo cargar el pronóstico. Revisa tu conexión e inténtalo de nuevo.'
              : 'No se pudo obtener tu ubicación. Revisa los permisos e inténtalo de nuevo.';
      _accion = 'Reintentar';
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dias = _pronostico;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _borde),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: _fondo,
                  foregroundColor: _verde,
                  child: Icon(Icons.wb_cloudy_outlined),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pronóstico de 7 días',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _tinta,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (dias != null)
                  IconButton(
                    icon: const Icon(Icons.refresh, color: _verde),
                    tooltip: 'Actualizar pronóstico',
                    onPressed: () => _cargar(pedirPermiso: true),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_cargando) ...[
              const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 8),
              const Text('Consultando el pronóstico de tu zona…'),
            ] else if (dias == null) ...[
              Text(_mensaje, style: const TextStyle(color: _suave)),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.my_location_outlined),
                  onPressed: () => _cargar(pedirPermiso: true),
                  label: Text(_accion),
                ),
              ),
            ] else ...[
              _DiaTiempo(dias.first, hoy: true),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, espacio) {
                  final columnas =
                      espacio.maxWidth >= 590
                          ? 6
                          : espacio.maxWidth >= 245
                          ? 3
                          : 2;
                  const espacioEntre = 6.0;
                  final ancho =
                      (espacio.maxWidth - espacioEntre * (columnas - 1)) /
                      columnas;
                  return Wrap(
                    spacing: espacioEntre,
                    runSpacing: espacioEntre,
                    children: [
                      for (final dia in dias.skip(1))
                        SizedBox(width: ancho, child: _DiaTiempo(dia)),
                    ],
                  );
                },
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed:
                      () =>
                          launchUrl(Uri.https('open-meteo.com', '/en/licence')),
                  child: const Text('Datos de Open-Meteo · CC BY 4.0'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiaTiempo extends StatelessWidget {
  const _DiaTiempo(this.dia, {this.hoy = false});

  final DiaPronostico dia;
  final bool hoy;

  (IconData, String, Color) get _condicion {
    const sol = Color(0xFFA76511);
    const agua = Color(0xFF286481);
    return switch (dia.codigo) {
      0 => (Icons.wb_sunny_outlined, 'Despejado', sol),
      1 || 2 => (Icons.wb_cloudy_outlined, 'Parcialmente nublado', sol),
      3 => (Icons.cloud_outlined, 'Nublado', _suave),
      45 || 48 => (Icons.air, 'Niebla', _suave),
      51 || 53 || 55 || 56 || 57 => (Icons.grain, 'Llovizna', agua),
      61 ||
      63 ||
      65 ||
      66 ||
      67 ||
      80 ||
      81 ||
      82 => (Icons.water_drop_outlined, 'Lluvia', agua),
      71 || 73 || 75 || 77 || 85 || 86 => (Icons.ac_unit, 'Nieve', agua),
      95 || 96 || 99 => (Icons.thunderstorm_outlined, 'Tormenta', agua),
      _ => (Icons.cloud_queue, 'Sin condición disponible', _suave),
    };
  }

  String _grados(double? valor) => valor == null ? '—' : '${valor.round()}°';

  @override
  Widget build(BuildContext context) {
    final (icono, condicion, color) = _condicion;
    final fecha = dia.fecha;
    final nombre =
        hoy ? 'Hoy' : '${_dias[fecha.weekday - 1]} ${fecha.day}/${fecha.month}';
    final maxima = _grados(dia.maxima);
    final minima = _grados(dia.minima);
    final lluvia =
        dia.probabilidadLluvia == null ? '—' : '${dia.probabilidadLluvia}%';
    final fuente =
        'Máxima $maxima, mínima $minima, probabilidad de lluvia $lluvia';
    return Semantics(
      label: '$nombre. $condicion. $fuente.',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: hoy ? const Color(0xFFE7F1E4) : _fondo,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hoy ? 12 : 5, vertical: 10),
          child:
              hoy
                  ? Row(
                    children: [
                      Icon(icono, size: 30, color: color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hoy · $condicion',
                          style: const TextStyle(
                            color: _tinta,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '$maxima / $minima   ·   $lluvia lluvia',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: _suave,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  )
                  : Column(
                    children: [
                      Text(
                        nombre,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _tinta,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Tooltip(
                        message: condicion,
                        child: Icon(icono, size: 22, color: color),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$maxima / $minima',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _tinta),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 3,
                        children: [
                          const Icon(
                            Icons.water_drop_outlined,
                            color: _suave,
                            size: 13,
                          ),
                          Text(
                            lluvia,
                            style: const TextStyle(color: _suave, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
        ),
      ),
    );
  }
}
