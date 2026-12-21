import 'package:flutter/services.dart';

import 'formatos_colombia.dart';

class FormateadorNumeroColombia extends TextInputFormatter {
  const FormateadorNumeroColombia({this.decimales = 2, this.maxEnteros});

  final int decimales;
  final int? maxEnteros;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue anterior,
    TextEditingValue nuevo,
  ) {
    if (!nuevo.composing.isCollapsed ||
        nuevo.text.isEmpty ||
        (anterior.text == nuevo.text && anterior.composing.isCollapsed)) {
      return nuevo;
    }
    var texto = nuevo.text;
    var seleccion =
        nuevo.selection.isValid
            ? nuevo.selection
            : TextSelection.collapsed(offset: texto.length);
    final cursor = seleccion.extentOffset;
    final textoAnterior = anterior.text;

    // Algunos teclados numéricos solo ofrecen punto como tecla decimal.
    if (decimales > 0 &&
        !textoAnterior.contains(',') &&
        cursor > 0 &&
        texto.length == textoAnterior.length + 1 &&
        texto[cursor - 1] == '.' &&
        texto.replaceRange(cursor - 1, cursor, '') == textoAnterior) {
      texto = texto.replaceRange(cursor - 1, cursor, ',');
    } else if (textoAnterior.isEmpty ||
        (anterior.selection.start == 0 &&
            anterior.selection.end == textoAnterior.length)) {
      final normalizado = normalizarNumeroColombia(
        texto,
        decimales: decimales,
        maxEnteros: maxEnteros,
      );
      if (normalizado == null && texto.contains('.')) return anterior;
      if (normalizado != null &&
          !texto.contains(',') &&
          normalizado.contains('.')) {
        texto = texto.replaceFirst('.', ',');
      }
    }

    // Si se borra solo un separador visual, borra también el dígito adyacente.
    if (anterior.selection.isValid &&
        anterior.selection.isCollapsed &&
        seleccion.isCollapsed &&
        cursor < textoAnterior.length &&
        textoAnterior.length == texto.length + 1 &&
        textoAnterior[cursor] == '.' &&
        textoAnterior.replaceRange(cursor, cursor + 1, '') == texto) {
      final borrarAtras = anterior.selection.extentOffset > cursor;
      final indice = borrarAtras ? cursor - 1 : cursor;
      if (indice >= 0 &&
          indice < texto.length &&
          RegExp(r'\d').hasMatch(texto[indice])) {
        texto = texto.replaceRange(indice, indice + 1, '');
        seleccion = TextSelection.collapsed(offset: indice);
      }
    }

    final coma = texto.indexOf(',');
    if (coma >= 0 && texto.indexOf('.', coma + 1) >= 0) return anterior;
    final limpio = texto.replaceAll('.', '');
    if (!RegExp(r'^\d*(?:,\d*)?$').hasMatch(limpio)) return anterior;
    final partes = limpio.split(',');
    final tieneComa = partes.length == 2;
    final entero = partes.first;
    if ((maxEnteros != null && entero.length > maxEnteros!) ||
        (tieneComa && (decimales == 0 || partes.last.length > decimales))) {
      return anterior;
    }
    final agregaCero = entero.isEmpty && tieneComa;
    final formateado =
        '${agruparMilesColombia(agregaCero ? '0' : entero)}${tieneComa ? ',${partes.last}' : ''}';

    int mapearCursor(int posicion) {
      var restantes =
          texto.substring(0, posicion).replaceAll('.', '').length +
          (agregaCero ? 1 : 0);
      var salida = 0;
      while (restantes > 0 && salida < formateado.length) {
        if (formateado[salida] != '.') restantes--;
        salida++;
      }
      return salida;
    }

    return TextEditingValue(
      text: formateado,
      selection: TextSelection(
        baseOffset: mapearCursor(seleccion.baseOffset),
        extentOffset: mapearCursor(seleccion.extentOffset),
      ),
    );
  }
}
