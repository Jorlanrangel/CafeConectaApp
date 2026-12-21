import 'package:cafeconecta_aplication/core/formateador_numero_colombia.dart';
import 'package:cafeconecta_aplication/core/formatos_colombia.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _edicion(String texto, [int? cursor]) => TextEditingValue(
  text: texto,
  selection: TextSelection.collapsed(offset: cursor ?? texto.length),
);

void main() {
  test('muestra miles con punto, decimales con coma y conserva el valor', () {
    expect(formatoNumero(200000), '200.000');
    expect(formatoCOP(200000.5), r'$200.000,5');
    expect(formatoNumero(-1234567.25), '-1.234.567,25');
    expect(leerNumeroColombia('1.234.567,25'), 1234567.25);
    expect(leerNumeroColombia('200.000'), 200000);
    expect(leerNumeroColombia('50.25'), 50.25);
    expect(leerNumeroColombia('4.000', decimales: 0), 4000);
    expect(leerNumeroColombia('850,999'), isNull);
  });

  test(
    'inserta los puntos mientras se escribe y admite la tecla decimal del móvil',
    () {
      const formato = FormateadorNumeroColombia(maxEnteros: 10);
      var actual = _edicion('');
      for (final caracter in '200000.50'.split('')) {
        actual = formato.formatEditUpdate(
          actual,
          _edicion('${actual.text}$caracter'),
        );
      }
      expect(actual.text, '200.000,50');
      expect(actual.selection.extentOffset, actual.text.length);
      expect(
        formato.formatEditUpdate(_edicion(''), _edicion('200.000')).text,
        '200.000',
      );
      expect(
        formato.formatEditUpdate(_edicion(''), _edicion('200.000,50')).text,
        '200.000,50',
      );
      expect(
        formato.formatEditUpdate(_edicion(''), _edicion('12.345.6')).text,
        isEmpty,
      );
      final parcial = _edicion('1.234,5');
      expect(formato.formatEditUpdate(parcial, _edicion('1.234,5.6')), parcial);
    },
  );

  test(
    'mantiene el cursor al editar y permite borrar junto a un separador',
    () {
      const formato = FormateadorNumeroColombia(decimales: 0);
      final editado = formato.formatEditUpdate(
        _edicion('12.345', 1),
        _edicion('192.345', 2),
      );
      expect(editado.text, '192.345');
      expect(editado.selection.extentOffset, 2);
      final atras = formato.formatEditUpdate(
        _edicion('1.234', 2),
        _edicion('1234', 1),
      );
      expect(atras.text, '234');
      expect(atras.selection.extentOffset, 0);
      final adelante = formato.formatEditUpdate(
        _edicion('1.234', 1),
        _edicion('1234', 1),
      );
      expect(adelante.text, '134');
      expect(adelante.selection.extentOffset, 1);
    },
  );
}
