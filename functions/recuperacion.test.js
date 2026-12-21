const assert = require('node:assert/strict');
const test = require('node:test');
const { huella, reservar, verificar } = require('./recuperacion');

const ahora = 1_000_000;
const buena = huella('clave-de-prueba', 'codigo', 'Ana', 'primero', '003456');
const mala = huella('clave-de-prueba', 'codigo', 'Ana', 'primero', '103456');

function crear() {
  return { ...reservar(undefined, ahora, 'primero', buena).registro, uid: 'ana' };
}

test('un código vence exactamente a los 90 segundos y se canjea una vez', () => {
  const registro = crear();
  assert.equal(verificar(registro, ahora + 90_000, 'primero', buena).error, 'codigo_vencido');
  const valido = verificar(registro, ahora + 89_999, 'primero', buena);
  assert.equal(valido.uid, 'ana');
  assert.equal(
    verificar({ ...registro, ...valido.cambios }, ahora + 89_999, 'primero', buena).error,
    'codigo_invalido',
  );
});

test('cinco códigos incorrectos bloquean el acceso aunque luego se ingrese el correcto', () => {
  const registro = crear();
  for (let intento = 1; intento <= 5; intento++) {
    const resultado = verificar(registro, ahora, 'primero', mala);
    assert.equal(resultado.error, intento === 5 ? 'intentos_agotados' : 'codigo_invalido');
    assert.equal(resultado.uid, undefined);
    Object.assign(registro, resultado.cambios);
  }
  assert.equal(verificar(registro, ahora, 'primero', buena).error, 'intentos_agotados');
});

test('reenviar invalida el reto anterior y respeta el límite por correo', () => {
  const primero = crear();
  assert.equal(reservar(primero, ahora + 29_999, 'segundo', buena).esperar, 1);
  const nuevo = huella('clave-de-prueba', 'codigo', 'Ana', 'segundo', '123456');
  const segundo = reservar(primero, ahora + 30_000, 'segundo', nuevo).registro;
  const listo = { ...segundo, uid: 'ana' };
  assert.equal(verificar(listo, ahora + 30_001, 'primero', buena).error, 'codigo_invalido');
  assert.equal(verificar(listo, ahora + 30_001, 'segundo', nuevo).uid, 'ana');

  const tercero = reservar(segundo, ahora + 60_000, 'tercero', buena).registro;
  assert.equal(reservar(tercero, ahora + 90_000, 'cuarto', buena).esperar, 810_000);
  assert.equal(reservar(tercero, ahora + 900_000, 'cuarto', buena).registro.envios, 1);
});

test('una solicitud sin código entregado no produce autorización', () => {
  const registro = reservar(undefined, ahora, 'primero', buena).registro;
  assert.equal(verificar(registro, ahora, 'primero', buena).error, 'codigo_invalido');
});
