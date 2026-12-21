import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/formatos_colombia.dart' show formatoNumero;

import 'liquidacion.dart';
import 'liquidacion_widgets.dart';
import 'semanas_liquidacion.dart';

const _verde = PdfColor.fromInt(0xFF28613E);
const _tinta = PdfColor.fromInt(0xFF20352A);
const _claro = PdfColor.fromInt(0xFFE7F1E4);
const _borde = PdfColor.fromInt(0xFFDCE7DA);

String nombreComprobanteLiquidacion(Liquidacion registro) {
  final referencia = registro.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
  return referencia.isEmpty
      ? 'liquidacion-cafeconecta'
      : 'liquidacion-$referencia';
}

Future<Uint8List> generarComprobanteLiquidacion(Liquidacion registro) {
  final semanas = agruparSemanasLiquidacion(registro.recolecciones);
  final documento = pw.Document(
    title: 'Comprobante de liquidación',
    author: 'CaféConecta',
  );
  documento.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      maxPages: semanas.length + registro.descuentos.length + 10,
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
      ),
      footer:
          (context) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 12),
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: _borde)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'CaféConecta  /  Liquidaciones',
                  style: const pw.TextStyle(fontSize: 9, color: _verde),
                ),
                pw.Text(
                  '${context.pageNumber} / ${context.pagesCount}',
                  style: const pw.TextStyle(fontSize: 9, color: _tinta),
                ),
              ],
            ),
          ),
      build:
          (context) => [
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: _verde,
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CAFÉCONECTA',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 10,
                      letterSpacing: 1.4,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Comprobante de liquidación',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    fechaLiquidacion(registro.fecha),
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            _tabla(
              ['Trabajador', 'Finca', 'Precio por kilo', 'Kilos liquidados'],
              [
                [
                  nombreTrabajador(registro.trabajador),
                  nombreFincaLiquidacion(registro.finca),
                  formatoCOP(registro.precio),
                  formatoKilos(registro.kilos),
                ],
              ],
              primeraColumnaNumerica: 2,
            ),
            pw.SizedBox(height: 14),
            _tabla(
              ['Pago bruto', 'Descuento por deudas', 'Total neto a pagar'],
              [
                [
                  formatoCOP(registro.totalBruto),
                  formatoCOP(registro.descontado),
                  formatoCOP(registro.total),
                ],
              ],
              primeraColumnaNumerica: 0,
              resaltarTotal: true,
            ),
            if (registro.id.isNotEmpty) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'Referencia ${registro.id}',
                style: const pw.TextStyle(fontSize: 9, color: _tinta),
              ),
            ],
            pw.SizedBox(height: 14),
            if (registro.descuentos.isEmpty)
              pw.Text(
                'Sin descuentos por deudas.',
                style: const pw.TextStyle(color: _tinta, fontSize: 10),
              )
            else
              _tabla(
                [
                  'Deuda descontada',
                  'Fecha',
                  'Valor descontado',
                  'Saldo de esta deuda',
                ],
                [
                  for (final descuento in registro.descuentos)
                    [
                      descuento.deuda.tipo.etiqueta +
                          (descuento.deuda.concepto.isEmpty
                              ? ''
                              : '\n${descuento.deuda.concepto}'),
                      fechaLiquidacion(descuento.deuda.fecha),
                      formatoCOP(descuento.centavos / 100),
                      formatoCOP(descuento.saldoResultante / 100),
                    ],
                ],
                primeraColumnaNumerica: 2,
              ),
            if (registro.saldoDeuda > 0) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'Saldo pendiente para la próxima liquidación  ${formatoCOP(registro.saldoDeuda)}',
                style: pw.TextStyle(
                  color: _tinta,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
            if (semanas.isEmpty) ...[
              pw.SizedBox(height: 16),
              pw.Text(
                'El desglose semanal no está disponible para esta liquidación.',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
            for (final semana in semanas)
              pw.Inseparable(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.SizedBox(height: 16),
                    pw.Text(
                      semana.etiqueta,
                      style: pw.TextStyle(
                        color: _verde,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    _tabla(
                      ['Día', 'Registros', 'Peso'],
                      [
                        for (final dia in semana.dias)
                          [
                            dia.etiqueta,
                            formatoNumero(dia.registros.length),
                            formatoKilos(dia.kilos),
                          ],
                        [
                          semana.etiquetaTotal,
                          formatoNumero(
                            semana.dias.fold<int>(
                              0,
                              (suma, dia) => suma + dia.registros.length,
                            ),
                          ),
                          formatoKilos(semana.kilos),
                        ],
                      ],
                      primeraColumnaNumerica: 1,
                      resaltarTotal: true,
                    ),
                  ],
                ),
              ),
          ],
    ),
  );
  return documento.save();
}

pw.Table _tabla(
  List<String> encabezados,
  List<List<String>> filas, {
  required int primeraColumnaNumerica,
  bool resaltarTotal = false,
}) => pw.TableHelper.fromTextArray(
  headers: encabezados,
  data: filas,
  headerAlignment: pw.Alignment.topLeft,
  cellAlignments: {
    for (var i = primeraColumnaNumerica; i < encabezados.length; i++)
      i: pw.Alignment.topRight,
  },
  border: pw.TableBorder(
    horizontalInside: const pw.BorderSide(color: _borde, width: 0.5),
  ),
  headerDecoration: const pw.BoxDecoration(color: _claro),
  headerStyle: pw.TextStyle(
    color: _tinta,
    fontSize: 9,
    fontWeight: pw.FontWeight.bold,
  ),
  cellStyle: const pw.TextStyle(color: _tinta, fontSize: 10),
  textStyleBuilder:
      (_, __, fila) =>
          resaltarTotal && fila == filas.length
              ? pw.TextStyle(
                color: _verde,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              )
              : null,
  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
  oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
);
