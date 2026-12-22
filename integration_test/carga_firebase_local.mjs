import assert from 'node:assert/strict';

const proyecto = 'demo-cafeconecta-qa';
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const base = `projects/${proyecto}/databases/(default)/documents`;
const firestore = `http://127.0.0.1:8080/v1/${base}`;
const rondas = 6;

async function enviar(url, cuerpo, token) {
  const respuesta = await fetch(url, {
    method: 'POST',
    redirect: 'error',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: JSON.stringify(cuerpo),
    signal: AbortSignal.timeout(20000),
  });
  if (!respuesta.ok) {
    const error = new Error(`Firebase local respondió HTTP ${respuesta.status}`);
    error.estado = respuesta.status;
    throw error;
  }
  return respuesta.json();
}

function distribucion(tiempos) {
  if (tiempos.length === 0) return null;
  const ordenados = tiempos.toSorted((a, b) => a - b);
  const percentil = fraccion => +ordenados[Math.ceil(ordenados.length * fraccion) - 1].toFixed(2);
  return { muestras: ordenados.length, p50Ms: percentil(.50), p95Ms: percentil(.95), p99Ms: percentil(.99) };
}

const sello = Date.now();
const cuentas = [];
for (let inicio = 0; inicio < 48; inicio += 6) {
  cuentas.push(...await Promise.all(Array.from({ length: 6 }, (_, i) =>
    enviar(auth + '/accounts:signUp?key=emulator-key', {
      email: `carga-${sello}-${inicio + i}@example.test`,
      password: 'CuentaLocalDeLaboratorio123',
      returnSecureToken: true,
    }),
  )));
}

const camposVenta = {
  fincaId: { stringValue: 'finca-lab' },
  totalPagar: { integerValue: '250000' },
  totalLatas: { integerValue: '5' },
};

async function leerVentas(cuenta) {
  const documentos = await enviar(`${firestore}/usuarios/${cuenta.localId}:runQuery`, {
    structuredQuery: {
      from: [{ collectionId: 'ventas' }],
      where: { fieldFilter: {
        field: { fieldPath: 'fincaId' },
        op: 'EQUAL',
        value: { stringValue: 'finca-lab' },
      } },
    },
  }, cuenta.idToken);
  return documentos.filter(item => item.document);
}

let inconsistencias = 0;
for (const usuarios of [1, 8, 24, 48]) {
  const activas = cuentas.slice(0, usuarios);
  const anteriores = await Promise.all(activas.map(leerVentas));
  const altas = new Array(usuarios).fill(0);
  const fases = { escrituras: [], consultas: [] };
  const errores = {};
  const inicio = performance.now();
  await Promise.all(activas.map(async (cuenta, indice) => {
    for (let vuelta = 0; vuelta < rondas; vuelta++) {
      try {
        const antes = performance.now();
        const nombre = `${base}/usuarios/${cuenta.localId}/ventas/${usuarios}-${vuelta}`;
        await enviar(firestore + ':commit', {
          writes: [{ update: { name: nombre, fields: camposVenta }, currentDocument: { exists: false } }],
        }, cuenta.idToken);
        altas[indice]++;
        fases.escrituras.push(performance.now() - antes);
        const consulta = performance.now();
        await leerVentas(cuenta);
        fases.consultas.push(performance.now() - consulta);
      } catch (error) {
        const clave = error.estado ?? error.name;
        errores[clave] = (errores[clave] ?? 0) + 1;
      }
    }
  }));
  const duracion = performance.now() - inicio;
  const posteriores = await Promise.all(activas.map(leerVentas));
  const diferencias = posteriores.filter((docs, i) => docs.length !== anteriores[i].length + altas[i]).length;
  inconsistencias += diferencias;
  const operaciones = fases.escrituras.length + fases.consultas.length;
  console.log(JSON.stringify({
    usuarios,
    ciclosSolicitados: usuarios * rondas,
    operacionesExitosas: operaciones,
    operacionesPorSegundo: +(operaciones / (duracion / 1000)).toFixed(2),
    duracionMs: +duracion.toFixed(2),
    escrituras: distribucion(fases.escrituras),
    consultas: distribucion(fases.consultas),
    errores,
    cuentasConDiferencias: diferencias,
  }));
}
assert.equal(inconsistencias, 0, 'Los conteos del servidor no coinciden con las altas confirmadas.');
