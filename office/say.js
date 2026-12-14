#!/usr/bin/env node
'use strict';

/* say.js v4 - emite eventos al dashboard Oficina de Agentes.
 * Escribe events.js con formato `window.EVENTS = [...]`, escritura atomica
 * (tmp + rename) y tope de 2000 eventos. Nunca borra eventos ajenos. */

const fs = require('fs');
const path = require('path');

const AIKIT_HOME = process.env.AIKIT_HOME || path.join(__dirname, '..');
const FILE = path.join(AIKIT_HOME, 'office', 'events.js');
const MAX_EVENTOS = 2000;

// CLI accepts legacy "opencode" and normalizes it to "glmcode" in events.
const EMISORES = ['claude', 'deepseek', 'glmocr', 'opencode', 'glmcode', 'glmflash', 'kimi', 'kimi3', 'gemini', 'qwenlocal', 'usuario', 'claude2', 'cds', 'cfree', 'ember', 'mimo', 'grok', 'minimax', 'hermes', 'libre'];
const EMISOR_NORMAL = { opencode: 'glmcode' };

const TIPOS = ['say', 'status', 'task', 'review', 'bug', 'meeting'];
const ESTADOS = ['pendiente', 'en_curso', 'hecha'];
const REVIEW_RES = ['aprobado', 'rechazado'];
const BUG_ESTADOS = ['abierto', 'arreglando', 'cerrado'];
const BUG_SEV = ['alta', 'media', 'baja'];
const MEET_ACCION = ['start', 'end'];

const AYUDA = [
  'Uso:',
  '  node say.js <emisor> say "<texto>" [--rol <nombre>]',
  '  node say.js <emisor> status [idle|trabajando] "<texto>" [--rol <nombre>]',
  '  node say.js <emisor> task <id> <pendiente|en_curso|hecha> "<texto>" [--rol <nombre>]',
  '  node say.js <emisor> review <taskId> <aprobado|rechazado> "<observaciones>" [--rol <nombre>]',
  '  node say.js <emisor> bug <bugId> <abierto|arreglando|cerrado> <alta|media|baja> "<descripcion>" [ruta_png] [--rol <nombre>]',
  '  node say.js <emisor> meeting start "<tema>" [id1 id2 ...]',
  '  node say.js <emisor> meeting end',
  'Emisores: ' + EMISORES.join(', '),
  'Nota: "opencode" se guarda como "glmcode" (legacy del dashboard v3).',
  'Pistas en el texto: role=code agent=programador pct=NN est=NNm rc=N (las lee el dashboard).',
].join('\n');

function salir(msg) {
  console.error('say.js: ' + msg);
  console.error(AYUDA);
  process.exit(1);
}

function leerEventos() {
  if (!fs.existsSync(FILE)) return [];
  const raw = fs.readFileSync(FILE, 'utf8');
  const a = raw.indexOf('[');
  const b = raw.lastIndexOf(']');
  if (a < 0 || b <= a) salir('events.js no contiene "window.EVENTS = [...]".');
  let lista;
  try {
    lista = JSON.parse(raw.slice(a, b + 1));
  } catch (err) {
    salir('events.js tiene JSON invalido (' + err.message + '). No se modifico el archivo.');
  }
  if (!Array.isArray(lista)) salir('window.EVENTS no es un array.');
  return lista;
}

function escribirEventos(lista) {
  const recortada = lista.slice(-MAX_EVENTOS);
  const salida = '/* events.js - generado por say.js. No editar a mano. */\n' +
    'window.EVENTS = ' + JSON.stringify(recortada, null, 2) + ';\n';
  const tmp = FILE + '.tmp';
  fs.writeFileSync(tmp, salida, 'utf8');
  fs.renameSync(tmp, FILE);
  return recortada.length;
}

function nuevoId() {
  return Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 8);
}

let args = process.argv.slice(2);

if (args.length === 1 && (args[0] === '-h' || args[0] === '--help')) {
  console.log(AYUDA);
  process.exit(0);
}

// --rol <nombre> es opcional en cualquier comando
let rol = null;
const ri = args.indexOf('--rol');
if (ri >= 0) {
  if (!args[ri + 1]) salir('falta el nombre tras --rol.');
  rol = args[ri + 1];
  args.splice(ri, 2);
}

let emisor = args.shift();
const tipo = args.shift();

if (!emisor || !tipo) salir('faltan argumentos.');
if (!EMISORES.includes(emisor)) salir('emisor invalido: "' + emisor + '". Validos: ' + EMISORES.join(', ') + '.');
if (!TIPOS.includes(tipo)) salir('tipo invalido: "' + tipo + '". Validos: ' + TIPOS.join(', ') + '.');

emisor = EMISOR_NORMAL[emisor] || emisor;
const ts = new Date().toISOString();
let evento;

function validaTaskId(taskId) {
  if (!taskId) salir('falta el id de la tarea.');
  if (!/^[A-Za-z0-9_-]{1,40}$/.test(taskId)) salir('id invalido: "' + taskId + '". Usa letras, numeros, "-" o "_".');
}

if (tipo === 'task') {
  const taskId = args.shift();
  const estado = args.shift();
  const texto = args.join(' ').trim();
  validaTaskId(taskId);
  if (!ESTADOS.includes(estado)) salir('estado invalido: "' + (estado || '') + '". Validos: ' + ESTADOS.join(', ') + '.');
  if (!texto) salir('falta el texto de la tarea.');
  evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, taskId: taskId, estado: estado, texto: texto };
} else if (tipo === 'status') {
  let estado = 'trabajando';
  if (args[0] === 'idle' || args[0] === 'trabajando') estado = args.shift();
  const texto = args.join(' ').trim();
  if (!texto) salir('falta el texto del estado.');
  evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, estado: estado, texto: texto };
} else if (tipo === 'review') {
  const taskId = args.shift();
  const resultado = args.shift();
  const texto = args.join(' ').trim();
  validaTaskId(taskId);
  if (!REVIEW_RES.includes(resultado)) salir('resultado invalido: "' + (resultado || '') + '". Validos: ' + REVIEW_RES.join(', ') + '.');
  if (!texto) salir('faltan las observaciones de la review.');
  evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, taskId: taskId, resultado: resultado, texto: texto };
} else if (tipo === 'bug') {
  const bugId = args.shift();
  const estado = args.shift();
  const sev = args.shift();
  validaTaskId(bugId);
  if (!BUG_ESTADOS.includes(estado)) salir('estado de bug invalido: "' + (estado || '') + '". Validos: ' + BUG_ESTADOS.join(', ') + '.');
  if (!BUG_SEV.includes(sev)) salir('severidad invalida: "' + (sev || '') + '". Validas: ' + BUG_SEV.join(', ') + '.');
  const resto = args.join(' ').trim();
  if (!resto) salir('falta la descripcion del bug.');
  // ultimo token puede ser una ruta a png
  let texto = resto, png = null;
  const m = /^(.*?)\s+((?:[A-Za-z]:[\\/]|\.{0,2}[\\/])?[^\s"]+\.png)$/i.exec(resto);
  if (m) { texto = m[1].trim(); png = m[2]; }
  if (!texto) salir('falta la descripcion del bug.');
  evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, bugId: bugId, estado: estado, severidad: sev, texto: texto };
  if (png) evento.png = png;
} else if (tipo === 'meeting') {
  const accion = args.shift();
  if (!MEET_ACCION.includes(accion)) salir('accion invalida: "' + (accion || '') + '". Validas: start|end.');
  if (accion === 'start') {
    const topic = args.shift();
    if (!topic) salir('falta el tema de la reunion: meeting start "<tema>" [ids...].');
    const ids = args.map(s => EMISOR_NORMAL[s] || s);
    evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, accion: 'start', topic: topic, ids: ids };
  } else {
    evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, accion: 'end' };
  }
} else {
  const texto = args.join(' ').trim();
  if (!texto) salir('falta el texto.');
  evento = { id: nuevoId(), ts: ts, emisor: emisor, tipo: tipo, texto: texto };
}

if (rol) evento.rol = rol;

const lista = leerEventos();
lista.push(evento);
const total = escribirEventos(lista);

console.log('ok: ' + emisor + ' ' + tipo +
  (tipo === 'task' ? ' ' + evento.taskId + ' ' + evento.estado : '') +
  (tipo === 'review' ? ' ' + evento.taskId + ' ' + evento.resultado : '') +
  (tipo === 'bug' ? ' ' + evento.bugId + ' ' + evento.estado + ' ' + evento.severidad : '') +
  (tipo === 'meeting' ? ' ' + evento.accion : '') +
  (rol ? ' rol=' + rol : '') +
  ' -> ' + total + ' eventos en events.js');
