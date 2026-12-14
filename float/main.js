'use strict';
const { app, BrowserWindow, ipcMain, globalShortcut, Tray, Menu, shell, nativeImage, screen } = require('electron');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFile } = require('child_process');

const FLOAT_DIR = __dirname;
const AIKIT_HOME = process.env.AIKIT_HOME || path.join(__dirname, '..');
const STATE_FILE = path.join(FLOAT_DIR, 'state.json');
const EVENTS_FILE = path.join(AIKIT_HOME, 'office', 'events.js');
const PROJECTS_FILE = path.join(FLOAT_DIR, 'projects.json');
const OFFICE_HTML = path.join(AIKIT_HOME, 'office', 'index.html');
const QUOTA_JS = path.join(AIKIT_HOME, 'office', 'quota.js');

const isSmoke = process.argv.includes('--smoke');
const shotIdx = process.argv.indexOf('--shot');
const SHOT = (shotIdx >= 0 && shotIdx + 1 < process.argv.length) ? process.argv[shotIdx + 1] : null;
// --page <archivo>: qué HTML abrir (por defecto office/index.html); con --shot sirve para probar una copia
const pageIdx = process.argv.indexOf('--page');
const PAGE = (pageIdx >= 0 && pageIdx + 1 < process.argv.length) ? path.resolve(process.argv[pageIdx + 1]) : OFFICE_HTML;
const isShot = !!SHOT;
const SIZES = { compact: [440, 330], wide: [760, 520] };

let win = null;
let tray = null;
let quitting = false;
let lastGood = null; // último JSON parseado correctamente
let curMode = 'compact';
let curOpacity = 0.88;
let watchTimer = null;
let quotaTimer = null;
let eventsWatcher = null;

function runQuota() {
  try { execFile('node', [QUOTA_JS], { windowsHide: true }, () => {}); } catch (e) {}
}

// --- datos ---

function parseEvents(raw) {
  const i = raw.indexOf('window.EVENTS');
  if (i === -1) throw new Error('sin marcador window.EVENTS');
  let s = raw.slice(i);
  s = s.replace(/^window\.EVENTS\s*=\s*/, '').replace(/;\s*$/, '').trim();
  return JSON.parse(s);
}

function readEvents() {
  try {
    const raw = fs.readFileSync(EVENTS_FILE, 'utf8');
    const arr = parseEvents(raw);
    lastGood = arr;
    return arr;
  } catch (e) {
    return lastGood || [];
  }
}

function parsePct(texto) {
  if (!texto) return null;
  const m = /pct=(\d+)/.exec(texto);
  return m ? parseInt(m[1], 10) : null;
}

function projectInfo(p) {
  const file = p && p.notes;
  if (!file) return { name: p && p.name, error: 'sin ruta' };
  try {
    const st = fs.statSync(file);
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
    let from = 0;
    for (let i = 0; i < lines.length; i++) {
      if (/DÓNDE QUEDÉ|Dónde quedé/.test(lines[i])) { from = i + 1; break; }
    }
    const picked = [];
    for (let i = from; i < lines.length && picked.length < 4; i++) {
      const l = lines[i].trim();
      if (l) picked.push(l);
    }
    return { name: p.name, mtime: st.mtime.toISOString(), lines: picked };
  } catch (e) {
    return { name: p.name, error: 'no existe' };
  }
}

function loadData() {
  const events = readEvents();
  const now = Date.now();
  const since48 = now - 48 * 3600 * 1000;

  // agents: por emisor, último status + hora del último evento
  const agentsMap = {};
  for (const ev of events) {
    if (!ev || !ev.emisor) continue;
    const a = agentsMap[ev.emisor] || { emisor: ev.emisor, status: null, ts: ev.ts };
    if (ev.ts > a.ts) a.ts = ev.ts;
    if (ev.tipo === 'status') a.status = { estado: ev.estado, texto: ev.texto || '' };
    agentsMap[ev.emisor] = a;
  }
  const agents = Object.values(agentsMap);

  // tasks: por taskId, último estado; solo últimas 48 h
  const tasksMap = {};
  for (const ev of events) {
    if (ev.tipo !== 'task' || !ev.taskId) continue;
    const t = Date.parse(ev.ts);
    if (!isNaN(t) && t < since48) continue;
    const cur = tasksMap[ev.taskId];
    if (!cur || ev.ts >= cur.ts) {
      tasksMap[ev.taskId] = { taskId: ev.taskId, estado: ev.estado, texto: ev.texto || '', emisor: ev.emisor, ts: ev.ts, pct: parsePct(ev.texto) };
    }
  }
  const tasks = Object.values(tasksMap);

  // events: últimos 15 say/bug
  const evs = events.filter(e => e.tipo === 'say' || e.tipo === 'bug').slice(-15).reverse();

  // projects
  let cfg = [];
  try { cfg = JSON.parse(fs.readFileSync(PROJECTS_FILE, 'utf8')); } catch (e) { cfg = []; }
  const projects = cfg.map(projectInfo);

  return { agents, tasks, events: evs, projects };
}

// --- ventana / bandeja / estado ---

function loadState() {
  try { return JSON.parse(fs.readFileSync(STATE_FILE, 'utf8')); } catch (e) { return null; }
}

function saveState() {
  if (isShot || isSmoke) return; // --shot/--smoke no deben tocar state.json
  try {
    if (!win || win.isMinimized() || !win.isVisible()) return;
    const b = win.getBounds();
    if (b.x < -10000 || b.y < -10000) return;
    const wa = screen.getDisplayMatching(b).workArea;
    const width = Math.min(Math.max(b.width, 320), wa.width);
    const height = Math.min(Math.max(b.height, 240), wa.height);
    fs.writeFileSync(STATE_FILE, JSON.stringify({ x: b.x, y: b.y, width, height, mode: curMode, opacity: curOpacity }, null, 2));
  } catch (e) {}
}

function createWindow() {
  const st = loadState();
  // estado inválido (tamaño basura < mínimo) → descartar TODO (posición y modo), arrancar compact
  const stValid = st && Number.isFinite(st.width) && Number.isFinite(st.height) && st.width >= 320 && st.height >= 240;
  curMode = (stValid && st.mode === 'wide') ? 'wide' : 'compact';
  curOpacity = (stValid && Number.isFinite(st.opacity)) ? Math.min(1, Math.max(0.4, st.opacity)) : 0.88;
  const [w, h] = SIZES[curMode];
  let width = w, height = h, x = null, y = null;
  if (stValid) {
    width = st.width; height = st.height;
    if (Number.isFinite(st.x) && Number.isFinite(st.y)) { x = st.x; y = st.y; }
  }
  // encajar la ventana entera dentro del workArea del display que le corresponde
  const wa = screen.getDisplayMatching({ x: x == null ? 0 : x, y: y == null ? 0 : y, width, height }).workArea;
  width = Math.min(Math.max(width, 320), wa.width);
  height = Math.min(Math.max(height, 240), wa.height);
  if (x == null) { x = wa.x + wa.width - width - 12; y = wa.y + 12; } // default: arriba-derecha
  x = Math.min(Math.max(x, wa.x), wa.x + wa.width - width);
  y = Math.min(Math.max(y, wa.y), wa.y + wa.height - height);
  const opts = {
    x, y, width, height, minWidth: 320, minHeight: 240,
    frame: false, transparent: true, backgroundColor: '#00000000',
    alwaysOnTop: true, skipTaskbar: true, resizable: true,
    webPreferences: { preload: path.join(FLOAT_DIR, 'preload.js'), contextIsolation: true, nodeIntegration: false }
  };
  win = new BrowserWindow(opts);
  if (isShot) { // --shot: errores del renderer a stdout como "JSERR <msg>" (gate: SHOT OK sin JSERR)
    const lvlNum = l => typeof l === 'number' ? l : ({ verbose: 0, info: 1, warning: 2, error: 3 }[String(l).toLowerCase()] ?? 0);
    win.webContents.on('console-message', (e, lvl, msg, line, src) => {
      // Electron >=30 emite (e, {level,message}); previos (e, levelNumber, message)
      const d = (lvl && typeof lvl === 'object') ? lvl : null;
      const lv = lvlNum(d ? d.level : lvl);
      const m = d ? d.message : msg;
      if (lv >= 3) console.log('JSERR ' + (m || '(sin mensaje)') + (src ? ' @' + String(src).split('/').pop() + ':' + line : ''));
    });
    win.webContents.on('render-process-gone', (e, d) => console.log('JSERR render-process-gone ' + ((d && d.reason) || '')));
  }
  { // autocura: renderer muerto/colgado -> reload tras 1 s; >3 por minuto -> recrear ventana
    const w0 = win; let heals = [];
    const heal = () => setTimeout(() => {
      if (win !== w0) return;
      if (w0.isDestroyed()) { createWindow(); return; }
      const now = Date.now(); heals = heals.filter(t => now - t < 60000); heals.push(now);
      if (heals.length > 3) { w0.destroy(); createWindow(); } else w0.reload();
    }, 1000);
    w0.webContents.on('render-process-gone', heal);
    w0.on('unresponsive', heal);
  }
  win.setAlwaysOnTop(true, 'screen-saver');
  win.setOpacity(curOpacity);
  win.loadFile(PAGE, { query: { float: '1', mode: curMode, opacity: String(curOpacity) } });

  win.on('close', (e) => { if (!quitting) { e.preventDefault(); win.hide(); } });

  let timer = null;
  const debounce = () => { clearTimeout(timer); timer = setTimeout(saveState, 500); };
  win.on('move', debounce);
  win.on('resize', debounce);
  win.on('minimize', () => { setTimeout(() => { if (win && !win.isDestroyed()) { win.restore(); win.showInactive(); } }, 50); });
  runQuota();
  clearInterval(quotaTimer);
  quotaTimer = setInterval(runQuota, 120000);
}

function affirmTop() {
  if (win && !win.isDestroyed()) {
    if (win.isMinimized()) win.restore();
    win.setAlwaysOnTop(true, 'screen-saver');
    win.moveTop();
  }
}

function makeTrayIcon() {
  const size = 16;
  const buf = Buffer.alloc(size * size * 4);
  for (let i = 0; i < size * size; i++) { // BGRA: verde
    buf[i * 4] = 40; buf[i * 4 + 1] = 200; buf[i * 4 + 2] = 90; buf[i * 4 + 3] = 255;
  }
  return nativeImage.createFromBitmap(buf, { width: size, height: size });
}

function createTray() {
  try {
    tray = new Tray(makeTrayIcon());
    const menu = Menu.buildFromTemplate([
      { label: 'Mostrar / Ocultar', click: () => { if (win.isVisible()) win.hide(); else { win.show(); win.moveTop(); } } },
      { label: 'Abrir oficina', click: () => shell.openPath(OFFICE_HTML) },
      { type: 'separator' },
      { label: 'Salir', click: () => { quitting = true; app.quit(); } }
    ]);
    tray.setToolTip('Equipo IA');
    tray.setContextMenu(menu);
    tray.on('click', () => { if (win.isVisible()) win.hide(); else { win.show(); win.moveTop(); } });
  } catch (e) {}
}

// fs.watch sobre events.js: empuja 'events-changed' (debounce 150 ms).
// Si el watch falla o el archivo se reemplaza (rename -> close), se re-arma.
function watchEvents() {
  if (quitting) return;
  try {
    const w = fs.watch(EVENTS_FILE, () => {
      clearTimeout(watchTimer);
  clearInterval(quotaTimer);
      watchTimer = setTimeout(() => { if (win && !win.isDestroyed()) win.webContents.send('events-changed'); }, 150);
    });
    eventsWatcher = w;
    w.on('error', () => { try { w.close(); } catch (e) {} });
    w.on('close', () => {
      if (eventsWatcher === w) eventsWatcher = null;
      if (!quitting) setTimeout(watchEvents, 2000);
    });
  } catch (e) {
    if (!quitting) setTimeout(watchEvents, 2000);
  }
}

// --- arranque ---

if (!isSmoke && !isShot) {
  if (!app.requestSingleInstanceLock()) {
    app.quit();
  } else {
    app.on('second-instance', () => { if (win && !win.isDestroyed()) { win.showInactive(); win.moveTop(); } else { createWindow(); } });
  }
}

app.whenReady().then(() => {
  if (isSmoke) {
    const d = loadData();
    console.log(`SMOKE OK agents=${d.agents.length} tasks=${d.tasks.length} projects=${d.projects.length}`);
    app.quit();
    return;
  }
  if (isShot) {
    createWindow();
    setTimeout(async () => {
      try {
        const img = await win.webContents.capturePage();
        fs.writeFileSync(SHOT, img.toPNG());
        const s = img.getSize();
        console.log(`SHOT OK ${s.width}x${s.height}`);
      } catch (e) {
        console.error('SHOT FAIL ' + e.message);
      }
      app.exit(0);
    }, 4000);
    return;
  }
  createWindow();
  createTray();
  globalShortcut.register('Control+Alt+E', () => {
    if (!win) return;
    if (win.isVisible()) win.hide(); else { win.show(); win.moveTop(); }
  });
  setInterval(affirmTop, 1500);
  watchEvents();
});

ipcMain.handle('load', () => loadData());
ipcMain.handle('set-mode', (e, m) => {
  curMode = (m === 'wide') ? 'wide' : 'compact';
  if (win) win.setSize(...SIZES[curMode]);
  saveState();
  return curMode;
});
ipcMain.handle('hide', () => { if (win) win.hide(); });
ipcMain.handle('resize-by', (e, dx, dy) => {
  if (!win) return null;
  const [px, py] = win.getPosition();
  const [w, h] = win.getSize();
  const wa = screen.getDisplayMatching({ x: px, y: py, width: w, height: h }).workArea;
  const width = Math.min(Math.max(320, w + (dx | 0)), wa.width);
  const height = Math.min(Math.max(240, h + (dy | 0)), wa.height);
  win.setBounds({ x: px, y: py, width, height });
  saveState();
  return null;
});
ipcMain.handle('set-opacity', (e, v) => {
  curOpacity = Math.min(1, Math.max(0.4, Number(v) || 0.88));
  if (win) win.setOpacity(curOpacity);
  saveState();
  return curOpacity;
});

app.on('before-quit', () => {
  quitting = true;
  if (eventsWatcher) { try { eventsWatcher.close(); } catch (e) {} eventsWatcher = null; }
  clearTimeout(watchTimer);
  clearInterval(quotaTimer);
  saveState();
  globalShortcut.unregisterAll();
});
app.on('window-all-closed', () => { if (quitting) app.quit(); });
