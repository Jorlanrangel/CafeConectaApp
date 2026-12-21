import '../../core/cola_sincronizacion.dart';
import 'cosecha_model.dart';

class CosechaRechazada extends RechazoSincronizacion {
  const CosechaRechazada(super.mensaje);
}

class ColaCosechas extends ColaSincronizacion<CosechaModel> {
  ColaCosechas({
    required super.directorio,
    required Future<void> Function(CosechaModel) enviar,
    super.alConfirmar,
  }) : super(
         codificar: (cosecha) => cosecha.toMap()..remove('registradaEn'),
         decodificar: CosechaModel.fromMap,
         enviar: (_, cosecha) => enviar(cosecha),
       );
}
