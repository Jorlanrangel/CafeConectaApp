import 'package:cafeconecta_aplication/features/home/contador_recoleccion.dart';
import 'package:cafeconecta_aplication/features/liquidacion/liquidacion.dart';
import 'package:cafeconecta_aplication/features/recoleccion/cosecha_model.dart';
import 'package:cafeconecta_aplication/fincas/finca_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final corte = DateTime.utc(2026, 12, 17, 18);
  final antes = corte.subtract(const Duration(minutes: 1));
  final despues = corte.add(const Duration(minutes: 1));

  CosechaModel cosecha(String id, double kilos, DateTime fecha) =>
      CosechaModel.fromMap({
        'kilos': kilos,
        'fecha': antes.toIso8601String(),
        'registradaEn': Timestamp.fromDate(fecha),
      }, id);

  Liquidacion liquidacion(double kilos, List<CosechaModel> detalle) =>
      Liquidacion.fromMap('pago', {
        'fecha': despues.toIso8601String(),
        'totalKilos': kilos,
        'recolecciones': [
          for (final cosecha in detalle)
            RecoleccionLiquidacion.fromMap(
              cosecha.toMap(),
              cosecha.id!,
            ).toMap(),
        ],
      });

  test(
    'mantiene el total al trasladar una cosecha a la liquidación sin duplicarla',
    () {
      final recogida = cosecha('recogida', 25.5, antes);
      final otra = cosecha('otra', 8, despues);
      final anterior = liquidacion(30, []);
      final pago = liquidacion(25.5, [recogida]);
      expect(
        calcularKilosRecolectados(
          pendientes: [recogida, otra],
          liquidaciones: [anterior],
        ),
        63.5,
      );
      expect(
        calcularKilosRecolectados(
          pendientes: [recogida, otra],
          liquidaciones: [anterior, pago],
        ),
        63.5,
      );
      expect(
        calcularKilosRecolectados(
          pendientes: [otra],
          liquidaciones: [anterior, pago],
        ),
        63.5,
      );
    },
  );

  test(
    'reinicia por fecha de registro y conserva el conteo de cosechas nuevas al liquidarlas',
    () {
      final antigua = cosecha('anterior', 25.5, antes);
      final nueva = cosecha('nueva', 8, despues);
      final pagoAnterior = liquidacion(25.5, [antigua]);
      final sinDetalle = liquidacion(100, []);
      expect(
        calcularKilosRecolectados(
          pendientes: [],
          liquidaciones: [pagoAnterior, sinDetalle],
          corte: corte,
        ),
        0,
      );
      expect(
        calcularKilosRecolectados(
          pendientes: [nueva],
          liquidaciones: [pagoAnterior],
          corte: corte,
        ),
        8,
      );
      final pagoMixto = liquidacion(33.5, [antigua, nueva]);
      expect(
        calcularKilosRecolectados(
          pendientes: [],
          liquidaciones: [pagoMixto],
          corte: corte,
        ),
        8,
      );
      final finca = FincaModel.fromMap({
        'reinicioRecoleccion': Timestamp.fromDate(corte),
      }, 'finca');
      expect(finca.reinicioRecoleccion, corte);
    },
  );
}
