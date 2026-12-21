import { createServer as createHttpServer } from 'node:http';
import { createServer, connect } from 'node:net';

const conexiones = new Set();
let conectado = true;
let fase = '';

createServer((cliente) => {
  if (!conectado) {
    cliente.destroy();
    return;
  }
  const servidor = connect({ host: '127.0.0.1', port: 8080 });
  conexiones.add(cliente);
  cliente.pipe(servidor).pipe(cliente);
  cliente.on('error', () => cliente.destroy());
  servidor.on('error', () => servidor.destroy());
  cliente.on('close', () => {
    conexiones.delete(cliente);
    servidor.destroy();
  });
  servidor.on('close', () => cliente.destroy());
}).listen(18080, '127.0.0.1');

createHttpServer((peticion, respuesta) => {
  if (peticion.method === 'GET' && peticion.url === '/fase') {
    respuesta.end(fase);
    return;
  }
  if (peticion.method === 'POST' && ['/fase/guardar', '/fase/reabrir'].includes(peticion.url)) {
    fase = peticion.url.split('/').at(-1);
    respuesta.writeHead(204).end();
    return;
  }
  if (peticion.method !== 'POST' || !['/conectar', '/desconectar'].includes(peticion.url)) {
    respuesta.writeHead(404).end();
    return;
  }
  conectado = peticion.url === '/conectar';
  if (!conectado) {
    for (const cliente of conexiones) cliente.destroy();
  }
  respuesta.writeHead(204).end();
}).listen(18081, '127.0.0.1');
