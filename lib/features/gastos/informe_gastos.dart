import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/formatos_colombia.dart';
import 'gasto_finca.dart';

const _verde = PdfColor.fromInt(0xFF28613E);
const _tinta = PdfColor.fromInt(0xFF20352A);
const _claro = PdfColor.fromInt(0xFFE7F1E4);
const _borde = PdfColor.fromInt(0xFFDCE7DA);

String _cop(int centavos) => formatoCOP(centavos / 100);

Future<Uint8List> generarInformeGastos(
  String finca,
  ResumenGastosFinca resumen, {
  required bool detalleAnual,
  int omitidos = 0,
}) {
  final movimientos = detalleAnual ? resumen.gastosAnio : resumen.gastosMes;
  final periodo = detalleAnual ? 'Año ${resumen.anio}' : resumen.etiquetaMes;
  final doc = pw.Document(
    title: 'Informe de gastos de finca',
    author: 'CaféConecta',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(34),
      maxPages: movimientos.length + 6,
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
      ),
      footer:
          (context) => pw.Container(
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: _borde)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'CaféConecta  /  Gastos de finca',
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
          (_) => [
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
                      fontSize: 10,
                      color: PdfColors.white,
                      letterSpacing: 1.4,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Informe de gastos de finca',
                    style: pw.TextStyle(
                      fontSize: 22,
                      color: PdfColors.white,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    '$finca  /  $periodo',
                    style: const pw.TextStyle(
                      fontSize: 11,
                      color: PdfColors.white,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            _tabla(
              [
                'Total mensual · ${resumen.etiquetaMes}',
                'Total anual · ${resumen.anio}',
              ],
              [
                [_cop(resumen.totalMes), _cop(resumen.totalAnio)],
              ],
              inicioNumerico: 0,
              total: true,
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Pagos a obreros incluye el monto neto de las liquidaciones de cosecha.',
              style: const pw.TextStyle(fontSize: 9, color: _tinta),
            ),
            if (omitidos > 0)
              pw.Text(
                '${formatoNumero(omitidos)} movimientos con fecha o monto incompleto quedaron fuera de los totales.',
                style: const pw.TextStyle(fontSize: 9, color: _tinta),
              ),
            _seccion('Gastos por categoría'),
            _tabla(
              ['Categoría', resumen.etiquetaMes, 'Año ${resumen.anio}'],
              [
                for (final categoria in CategoriaGasto.values)
                  [
                    categoria.etiqueta,
                    _cop(resumen.porCategoriaMes[categoria]!),
                    _cop(resumen.porCategoriaAnio[categoria]!),
                  ],
              ],
              inicioNumerico: 1,
            ),
            if (detalleAnual) ...[
              _seccion('Gastos por mes'),
              _tabla(
                ['Mes', 'Total'],
                [
                  for (final (indice, monto) in resumen.porMes.indexed)
                    [mesesGastos[indice], _cop(monto)],
                ],
                inicioNumerico: 1,
              ),
            ],
            if (movimientos.isEmpty) ...[
              _seccion('Movimientos · $periodo'),
              pw.Text(
                'No hay movimientos para este periodo.',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ] else
              _tabla(
                ['Fecha', 'Categoría', 'Movimientos · $periodo', 'Monto'],
                [
                  for (final gasto in movimientos)
                    [
                      fechaGasto(gasto.fecha),
                      gasto.categoria.etiqueta,
                      gasto.concepto.isEmpty ? gasto.origen : gasto.concepto,
                      _cop(gasto.centavos),
                    ],
                ],
                inicioNumerico: 3,
                margenSuperior: true,
              ),
          ],
    ),
  );
  return doc.save();
}

pw.Widget _seccion(String titulo) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 15, bottom: 6),
  child: pw.Text(
    titulo,
    style: pw.TextStyle(
      color: _verde,
      fontSize: 13,
      fontWeight: pw.FontWeight.bold,
    ),
  ),
);

pw.Table _tabla(
  List<String> columnas,
  List<List<String>> datos, {
  required int inicioNumerico,
  bool total = false,
  bool margenSuperior = false,
}) => pw.TableHelper.fromTextArray(
  headers: columnas,
  data: datos,
  headerAlignment: pw.Alignment.topLeft,
  headerPadding:
      margenSuperior ? const pw.EdgeInsets.fromLTRB(8, 10, 8, 6) : null,
  cellAlignments: {
    for (var i = inicioNumerico; i < columnas.length; i++)
      i: pw.Alignment.topRight,
  },
  headerDecoration: const pw.BoxDecoration(color: _claro),
  oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
  border: const pw.TableBorder(
    horizontalInside: pw.BorderSide(color: _borde, width: 0.5),
  ),
  headerStyle: pw.TextStyle(
    color: _tinta,
    fontSize: 9,
    fontWeight: pw.FontWeight.bold,
  ),
  cellStyle: pw.TextStyle(
    color: total ? _verde : _tinta,
    fontSize: total ? 14 : 9,
    fontWeight: total ? pw.FontWeight.bold : pw.FontWeight.normal,
  ),
  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
  columnWidths:
      columnas.length == 4
          ? const {
            0: pw.FlexColumnWidth(1.15),
            1: pw.FlexColumnWidth(1.4),
            2: pw.FlexColumnWidth(3),
            3: pw.FlexColumnWidth(1.15),
          }
          : null,
);
