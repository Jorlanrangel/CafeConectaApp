String formatoCOP(num? valor) =>
    valor == null ? 'Sin dato' : '\$${formatoNumero(valor)}';

final _gruposDeMiles = RegExp(r'\B(?=(\d{3})+(?!\d))');

String agruparMilesColombia(String entero) =>
    entero.replaceAll(_gruposDeMiles, '.');

String formatoNumero(num valor, {int decimales = 2}) {
  if (valor is double && valor.isFinite && valor.abs() >= 1e21) {
    return agruparMilesColombia(BigInt.from(valor).toString());
  }
  final partes = (valor is int
          ? valor.toString()
          : valor.toStringAsFixed(decimales))
      .split('.');
  final entero = agruparMilesColombia(partes.first);
  if (partes.length == 1) return entero;
  final fraccion = partes.last.replaceFirst(RegExp(r'0+$'), '');
  return fraccion.isEmpty ? entero : '$entero,$fraccion';
}

/// Los puntos agrupados son miles. Un punto sin agrupar puede ser decimal.
String? normalizarNumeroColombia(
  String texto, {
  int decimales = 2,
  int? maxEnteros,
}) {
  final entrada = texto.trim();
  final grupos = RegExp(
    r'^(\d+|\d{1,3}(?:\.\d{3})+)(?:,(\d+))?$',
  ).firstMatch(entrada);
  final alternativo =
      grupos == null ? RegExp(r'^(\d+)\.(\d+)$').firstMatch(entrada) : null;
  final coincidencia = grupos ?? alternativo;
  if (coincidencia == null) return null;
  final entero = coincidencia[1]!.replaceAll('.', '');
  final fraccion = coincidencia[2] ?? '';
  if (fraccion.length > decimales ||
      (maxEnteros != null && entero.length > maxEnteros)) {
    return null;
  }
  return fraccion.isEmpty ? entero : '$entero.$fraccion';
}

double? leerNumeroColombia(String texto, {int decimales = 2, int? maxEnteros}) {
  final normalizado = normalizarNumeroColombia(
    texto,
    decimales: decimales,
    maxEnteros: maxEnteros,
  );
  if (normalizado == null) return null;
  final valor = double.tryParse(normalizado);
  return valor != null && valor.isFinite ? valor : null;
}
