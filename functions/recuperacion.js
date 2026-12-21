const { createHmac, timingSafeEqual } = require('node:crypto');

const vigencia = 90_000;
const esperaReenvio = 30_000;
const ventanaEnvios = 15 * 60_000;
const maxEnvios = 3;
const maxIntentos = 5;

function huella(clave, ...valores) {
  return createHmac('sha256', clave).update(JSON.stringify(valores)).digest('hex');
}

function reservar(anterior, ahora, id, huellaCodigo) {
  const inicioVentana = anterior?.inicioVentana ?? ahora;
  const ventanaActiva = ahora - inicioVentana < ventanaEnvios;
  const envios = ventanaActiva ? anterior?.envios ?? 0 : 0;
  const disponible = Math.max(
    anterior?.reenviarDesde ?? 0,
    envios >= maxEnvios ? inicioVentana + ventanaEnvios : 0,
  );
  if (disponible > ahora) return { esperar: disponible - ahora };
  return {
    registro: {
      id,
      huellaCodigo,
      expira: ahora + vigencia,
      reenviarDesde: ahora + esperaReenvio,
      inicioVentana: ventanaActiva ? inicioVentana : ahora,
      envios: envios + 1,
      intentos: 0,
      uid: null,
      usado: false,
      eliminarEn: new Date(ahora + ventanaEnvios),
    },
  };
}

function verificar(registro, ahora, id, huellaCodigo) {
  if (!registro || registro.id !== id || registro.usado) {
    return { error: 'codigo_invalido' };
  }
  if (ahora >= registro.expira) return { error: 'codigo_vencido' };
  if (registro.intentos >= maxIntentos) return { error: 'intentos_agotados' };
  const iguales = timingSafeEqual(
    Buffer.from(registro.huellaCodigo, 'hex'),
    Buffer.from(huellaCodigo, 'hex'),
  );
  if (!iguales || !registro.uid) {
    const intentos = registro.intentos + 1;
    return {
      cambios: { intentos },
      error: intentos >= maxIntentos ? 'intentos_agotados' : 'codigo_invalido',
    };
  }
  return {
    cambios: { usado: true },
    uid: registro.uid,
  };
}

module.exports = { huella, reservar, verificar };
