const { randomBytes, randomInt } = require('node:crypto');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { defineSecret, defineString } = require('firebase-functions/params');
const { onRequest } = require('firebase-functions/v2/https');
const { warn } = require('firebase-functions/logger');
const { huella, reservar, verificar } = require('./recuperacion');

initializeApp();

const claveCorreo = defineSecret('RESEND_API_KEY');
const claveRecuperacion = defineSecret('RECUPERACION_CLAVE');
const remitente = defineString('RECUPERACION_REMITENTE');
const correoValido = /^[^\s@]+@[^\s@]+\.[^\s@]+$/u;
const idValido = /^[0-9a-f]{32}$/u;
const codigoValido = /^\d{6}$/u;
const db = getFirestore();
const recuperaciones = db.collection('_recuperacionPrivada');

async function cuentaPorCorreo(correo) {
  try {
    const usuario = await getAuth().getUserByEmail(correo);
    return usuario.disabled ? null : usuario;
  } catch (error) {
    if (error.code !== 'auth/user-not-found') throw error;
    return null;
  }
}

async function enviarCorreo(correo, id, codigo) {
  const respuesta = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${claveCorreo.value()}`,
      'Content-Type': 'application/json',
      'Idempotency-Key': `recuperacion/${id}`,
    },
    body: JSON.stringify({
      from: remitente.value(),
      to: [correo],
      subject: 'Tu código para restablecer la contraseña de Café Conecta',
      text: [
        'Hola, te escribimos del equipo de Café Conecta para restablecer la contraseña.',
        `Tu código es ${codigo}. Vence en 1 minuto y 30 segundos y se puede usar una sola vez.`,
        'Si no solicitaste un cambio de contraseña, puedes ignorar este mensaje.',
      ].join('\n\n'),
    }),
    signal: AbortSignal.timeout(8000),
  });
  if (!respuesta.ok) throw new Error('envio_no_disponible');
}

async function iniciar(correo, doc, clave) {
  const id = randomBytes(16).toString('hex');
  const codigo = String(randomInt(1_000_000)).padStart(6, '0');
  const digest = huella(clave, 'codigo', correo, id, codigo);
  const resultado = await db.runTransaction(async (tx) => {
    const anterior = (await tx.get(doc)).data();
    const ahora = Date.now();
    const estado = reservar(anterior, ahora, id, digest);
    if (!estado.registro) return estado;

    // Presupuesto de envío de todo el servicio, además del límite por correo.
    const minuto = Math.floor(ahora / 60_000);
    const cuota = recuperaciones.doc('_cuotaEnvios');
    const limite = (await tx.get(cuota)).data();
    const envios = limite?.minuto === minuto ? limite.envios : 0;
    if (envios >= 30) return { esperar: (minuto + 1) * 60_000 - ahora };

    tx.set(cuota, { minuto, envios: envios + 1 });
    tx.set(doc, estado.registro);
    return estado;
  });
  if (resultado.esperar) return { error: 'limite', esperar: resultado.esperar };

  const usuario = await cuentaPorCorreo(correo);
  if (usuario) {
    try {
      await enviarCorreo(correo, id, codigo);
      await db.runTransaction(async (tx) => {
        const actual = (await tx.get(doc)).data();
        if (actual?.id === id) tx.update(doc, { uid: usuario.uid });
      });
    } catch (_) {
      // No exponer si el correo pertenece a una cuenta ni registrar datos sensibles.
      warn('No se pudo entregar o activar un código de recuperación.');
    }
  }

  const ahora = Date.now();
  return {
    id,
    vigencia: Math.max(0, resultado.registro.expira - ahora),
    reenvio: Math.max(0, resultado.registro.reenviarDesde - ahora),
  };
}

async function canjear(correo, doc, clave, id, codigo) {
  const digest = huella(clave, 'codigo', correo, id, codigo);
  const resultado = await db.runTransaction(async (tx) => {
    const registro = (await tx.get(doc)).data();
    const estado = verificar(registro, Date.now(), id, digest);
    if (estado.cambios) tx.update(doc, estado.cambios);
    return estado;
  });
  if (resultado.error) return { error: resultado.error };
  const usuario = await cuentaPorCorreo(correo);
  if (usuario?.uid !== resultado.uid) return { error: 'codigo_invalido' };

  // Firebase conserva el control de la política de contraseñas y usa su propia
  // autorización de un solo uso para confirmar el cambio dentro de Flutter.
  const enlace = await getAuth().generatePasswordResetLink(usuario.email);
  const autorizacion = new URL(enlace).searchParams.get('oobCode');
  if (!autorizacion) throw new Error('autorizacion_no_disponible');
  return { autorizacion };
}

exports.passwordRecovery = onRequest(
  {
    region: 'us-central1',
    cors: true,
    maxInstances: 5,
    timeoutSeconds: 30,
    secrets: [claveCorreo, claveRecuperacion],
  },
  async (req, res) => {
    res.set('Cache-Control', 'no-store');
    if (req.method !== 'POST') return res.status(405).json({ error: 'metodo' });
    if (!req.is('application/json') || req.rawBody.length > 1024) {
      return res.status(400).json({ error: 'datos_invalidos' });
    }
    const cuerpo = req.body;
    const correo = typeof cuerpo?.correo === 'string'
      ? cuerpo.correo.trim().toLowerCase()
      : '';
    if (correo.length > 254 || !correoValido.test(correo)) {
      return res.status(400).json({ error: 'correo_invalido' });
    }

    try {
      const clave = claveRecuperacion.value();
      const doc = recuperaciones.doc(huella(clave, 'correo', correo));
      if (cuerpo.accion === 'enviar') {
        const resultado = await iniciar(correo, doc, clave);
        return res.status(resultado.error ? 429 : 200).json(resultado);
      }
      if (cuerpo.accion === 'verificar' && typeof cuerpo.id === 'string'
          && idValido.test(cuerpo.id) && typeof cuerpo.codigo === 'string'
          && codigoValido.test(cuerpo.codigo)) {
        const resultado = await canjear(correo, doc, clave, cuerpo.id, cuerpo.codigo);
        return res.status(resultado.error ? 400 : 200).json(resultado);
      }
      return res.status(400).json({ error: 'datos_invalidos' });
    } catch (_) {
      warn('La operación de recuperación no pudo completarse.');
      return res.status(503).json({ error: 'no_disponible' });
    }
  },
);
