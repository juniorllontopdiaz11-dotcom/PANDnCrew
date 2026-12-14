#!/usr/bin/env node
// Medidor de cupo del equipo -> office/quota_data.js (sin dependencias)
const { execFileSync } = require('child_process');
const fs = require('fs');
const https = require('https');
const os = require('os');
const path = require('path');

const T = process.env.AIKIT_HOME || path.join(__dirname, '..');
const OFF = path.join(T, 'office');
const CACHE_FILE = path.join(OFF, 'quota_cache.json');
const CACHE_TTL = 10 * 60 * 1000;
const iso = d => d.toISOString();
const clamp = v => Math.max(0, Math.min(100, v));
const num = v => (typeof v === 'number' && Number.isFinite(v)) ? v : null;
const now = new Date();
const nowMs = now.getTime();

function resolveBin(name, fallbacks) {
  if (process.platform !== 'win32') return name;
  const dirs = (process.env.PATH || '').split(path.delimiter).filter(Boolean);
  for (const d of dirs) {
    const exe = path.join(d, name + '.exe');
    if (fs.existsSync(exe)) return exe;
    const cmd = path.join(d, name + '.cmd');
    if (fs.existsSync(cmd)) {
      try {
        const m = fs.readFileSync(cmd, 'utf8').match(/%dp0%[\\/]([^"\r\n]+\.exe)/i);
        if (m) {
          const target = path.resolve(d, m[1]);
          if (fs.existsSync(target)) return target;
        }
      } catch (_) {}
    }
  }
  for (const fb of (fallbacks || [])) {
    if (fb && fs.existsSync(fb)) return fb;
  }
  return name;
}

function runCmd(name, fallbacks, args, extra) {
  return execFileSync(resolveBin(name, fallbacks), args, Object.assign({
    encoding: 'utf8',
    timeout: 20000,
    windowsHide: true,
    input: '',
    stdio: ['pipe', 'pipe', 'pipe'],
  }, extra));
}

function maxReset(list) {
  const valid = list.filter(x => typeof x === 'string' && x && !isNaN(Date.parse(x)));
  return valid.length ? valid.reduce((a, b) => Date.parse(b) > Date.parse(a) ? b : a) : null;
}

let cache = {}, cacheDirty = false;
try {
  const raw = JSON.parse(fs.readFileSync(CACHE_FILE, 'utf8'));
  if (raw && typeof raw === 'object' && !Array.isArray(raw)) cache = raw;
} catch (_) {}

function withCache(key, fetchFn) {
  const ent = cache[key];
  if (ent && typeof ent.ts === 'number' && nowMs - ent.ts >= 0 && nowMs - ent.ts < CACHE_TTL) {
    return ent.data || null;
  }
  let data = null;
  try { data = fetchFn(); } catch (_) { data = null; }
  cache[key] = { ts: nowMs, data: data };
  cacheDirty = true;
  return data;
}

const npmDir = path.join(process.env.APPDATA || path.join(os.homedir(), 'AppData', 'Roaming'), 'npm');

// ---- go ----
function buildGoFromQuota(j) {
  const pct5h = num(j.pct5h), pctWeek = num(j.pctWeek), pctMonth = num(j.pctMonth);
  const lim5h = !!j.lim5h || (pct5h || 0) >= 100;
  const limWeek = !!j.limWeek || (pctWeek || 0) >= 100;
  const limMonth = !!j.limMonth || (pctMonth || 0) >= 100;
  const out = lim5h || limWeek || limMonth;
  const until = maxReset([lim5h ? j.reset5h : null, limWeek ? j.resetWeek : null, limMonth ? j.resetMonth : null]);
  return {pct5h: pct5h, pctWeek: pctWeek, pctMonth: pctMonth,
          reset5h: j.reset5h || null, resetWeek: j.resetWeek || null, resetMonth: j.resetMonth || null,
          left: clamp(100 - Math.max(pct5h || 0, pctWeek || 0, pctMonth || 0)), out: out, until: until};
}

function fetchGo() {
  const raw = runCmd('opencode', [path.join(npmDir, 'node_modules/@opencode/cli/bin/opencode.exe')], ['api', 'experimental.usage.limits']);
  const d = JSON.parse(raw);
  const go = d && d.data && d.data.go;
  if (!go || typeof go !== 'object' || (!go.rolling && !go.weekly && !go.monthly)) throw new Error('bad go json');
  const r = go.rolling, w = go.weekly, m = go.monthly;
  const msIso = b => (b && num(b.resetsAt) !== null) ? iso(new Date(b.resetsAt)) : null;
  return buildGoFromQuota({
    pct5h: r ? num(r.percent) : null, pctWeek: w ? num(w.percent) : null, pctMonth: m ? num(m.percent) : null,
    lim5h: !!(r && r.limited), limWeek: !!(w && w.limited), limMonth: !!(m && m.limited),
    reset5h: msIso(r), resetWeek: msIso(w), resetMonth: msIso(m),
  });
}

let g = withCache('go', fetchGo);
if (!g) {
  try {
    g = buildGoFromQuota(JSON.parse(fs.readFileSync(path.join(OFF, 'go_quota.json'), 'utf8')));
  } catch (e) {
    g = {pct5h: null, pctWeek: null, pctMonth: null, reset5h: null, resetWeek: null, resetMonth: null,
         left: null, out: false, until: null};
  }
}

// ---- deepseek / cds (suma col3 de hoy + saldo real API) ----
const today = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
let todayUsd = 0;
try {
  fs.readFileSync(path.join(T, 'deepseek_spend.tsv'), 'utf8').split(/\r?\n/).forEach(l => {
    const c = l.split('\t');
    if (c[0] === today) todayUsd += parseFloat(c[2]) || 0;
  });
} catch (e) {}
todayUsd = Math.round(todayUsd * 1e6) / 1e6;
let capUsd = parseFloat(process.env.DS_CAP_USD);
if (isNaN(capUsd) || capUsd <= 0) capUsd = 0.50;

function fetchDsBalance(cb) {
  const key = (process.env.DEEPSEEK_API_KEY || '').trim();
  if (!key) return cb(null);
  let done = false, tm = null;
  const finish = v => { if (done) return; done = true; clearTimeout(tm); cb(v); };
  try {
    const req = https.get('https://api.deepseek.com/user/balance', {
      agent: false, headers: { Authorization: 'Bearer ' + key }, timeout: 8000,
    }, res => {
      if (res.statusCode !== 200) { res.resume(); return finish(null); }
      let body = '';
      res.setEncoding('utf8');
      res.on('data', c => { body += c; });
      res.on('end', () => {
        try {
          const j = JSON.parse(body);
          const raw = j && j.balance_infos && j.balance_infos[0] && j.balance_infos[0].total_balance;
          const b = parseFloat(raw);
          finish(Number.isFinite(b) ? Math.round(b * 1e6) / 1e6 : null);
        } catch (e) { finish(null); }
      });
      res.on('error', () => finish(null));
    });
    tm = setTimeout(() => { req.destroy(); finish(null); }, 8000);
    req.on('timeout', () => { req.destroy(); finish(null); });
    req.on('error', () => finish(null));
  } catch (e) { finish(null); }
}

function buildDs(balanceUsd) {
  let spentTodayUsd = null;
  if (balanceUsd !== null) {
    let day = null;
    const dayFile = path.join(OFF, 'ds_day.json');
    try { day = JSON.parse(fs.readFileSync(dayFile, 'utf8')); } catch (e) {}
    if (!day || day.date !== today || typeof day.startUsd !== 'number' || !Number.isFinite(day.startUsd)) {
      day = {date: today, startUsd: balanceUsd};
      try { fs.writeFileSync(dayFile, JSON.stringify(day) + '\n'); } catch (e) {}
    }
    spentTodayUsd = Math.round((day.startUsd - balanceUsd) * 1e6) / 1e6;
  }
  const dsOut = (balanceUsd !== null && balanceUsd < 0.30) || todayUsd >= capUsd;
  let midnight = null;
  if (dsOut) midnight = iso(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1, 0, 0, 0, 0));
  return {todayUsd: todayUsd, capUsd: capUsd, balanceUsd: balanceUsd, spentTodayUsd: spentTodayUsd,
          left: clamp(100 - todayUsd / capUsd * 100), out: dsOut, until: midnight};
}

// ---- gemini / claude2 (CLI en tiempo real + fallback rateLimited) ----
function rateLimited(roles) {
  let out = false, until = null, note = '';
  let lines = [];
  try { lines = fs.readFileSync(path.join(T, 'briefs', 'trace.jsonl'), 'utf8').trim().split(/\r?\n/); } catch (e) {}
  for (const ln of lines.slice(-30)) {
    let e; try { e = JSON.parse(ln); } catch (_) { continue; }
    if (!roles.includes(e.role)) continue;
    const ts = Date.parse(e.ts); if (isNaN(ts)) continue;
    const age = now.getTime() - ts; if (age < 0 || age > 5 * 3600 * 1000) continue;
    if (e.rc === 0) { out = false; until = null; note = ''; continue; }
    if (!e.rc) continue;
    let txt; try { txt = fs.readFileSync(path.join(T, 'briefs', 'runs', e.brief + '_console.txt'), 'utf8'); } catch (_) { continue; }
    const m = txt.split(/\r?\n/).slice(-40).join('\n').match(/.*(quota|429|rate.?limit|usage limit|exhausted).*/i);
    if (m) { out = true; until = iso(new Date(ts + 5 * 3600 * 1000)); note = m[0].slice(0, 120); }
  }
  return {left: null, out: out, until: until, note: note};
}

function fetchGemini() {
  const raw = runCmd('agy', [path.join(os.homedir(), '.gemini', 'bin', 'agy.exe')], ['usage', '--json']);
  const d = JSON.parse(raw);
  if (d && d.status && d.status !== 'SUCCESS') throw new Error('agy status');
  const groups = (d && d.command && d.command.data && Array.isArray(d.command.data.groups)) ? d.command.data.groups : [];
  const buckets = groups.flatMap(gr => Array.isArray(gr && gr.buckets) ? gr.buckets : []);
  const want = ['gemini-5h', 'gemini-weekly']
    .map(id => buckets.find(b => b && b.id === id))
    .filter(b => b && num(b.remaining_fraction) !== null);
  if (!want.length) throw new Error('no gemini buckets');
  const minFrac = Math.min(...want.map(b => b.remaining_fraction));
  const left = clamp(Math.round(minFrac * 100));
  const out = left <= 0;
  const until = out ? maxReset(want.filter(b => Math.round(b.remaining_fraction * 100) <= 0).map(b => b.reset_time)) : null;
  return {left: left, out: out, until: until, note: ''};
}

function fetchClaude2() {
  const cfgDir = path.join(os.homedir(), '.claude-sub');
  const raw = runCmd('claude', [path.join(npmDir, 'node_modules/@anthropic-ai/claude-code/bin/claude.exe')],
    ['-p', '/usage', '--no-session-persistence', '--output-format', 'json'],
    {env: Object.assign({}, process.env, {CLAUDE_CONFIG_DIR: cfgDir})});
  const res = JSON.parse(raw);
  if (!res || res.is_error) throw new Error('claude error');
  const cj = JSON.parse(fs.readFileSync(path.join(cfgDir, '.claude.json'), 'utf8'));
  const u = cj && cj.cachedUsageUtilization && cj.cachedUsageUtilization.utilization;
  const fh = u && u.five_hour, sd = u && u.seven_day;
  const pct5h = fh ? num(fh.utilization) : null;
  const pctWeek = sd ? num(sd.utilization) : null;
  if (pct5h === null && pctWeek === null) throw new Error('no claude usage');
  const mx = Math.max(pct5h || 0, pctWeek || 0);
  const left = clamp(100 - mx);
  const out = mx >= 100;
  const until = out ? maxReset([(pct5h || 0) >= 100 ? fh && fh.resets_at : null,
                                (pctWeek || 0) >= 100 ? sd && sd.resets_at : null]) : null;
  return {pct5h: pct5h, pctWeek: pctWeek, reset5h: (fh && fh.resets_at) || null, resetWeek: (sd && sd.resets_at) || null,
          left: left, out: out, until: until, note: ''};
}

const gemini = withCache('gemini', fetchGemini) || rateLimited(['gemini', 'gpro', 'gneon', 'gorch']);
const claude2 = withCache('claude2', fetchClaude2) || rateLimited(['claude2']);
if (cacheDirty) {
  try { fs.writeFileSync(CACHE_FILE, JSON.stringify(cache, null, 2) + '\n'); } catch (_) {}
}

fetchDsBalance(balanceUsd => {
  const ds = buildDs(balanceUsd);
  const QUOTA = {
    ts: iso(now),
    prov: {
      go: g,
      deepseek: ds,
      gemini: gemini,
      claude2: claude2,
      cds: ds,
      free: {left: null, out: false},
      local: {left: null, out: false},
    },
    roles: {code: "go", multi: "go", fast: "go", review: "go", design: "go", ds: "go", glm53: "go", kimi3: "go", kimi31: "go",
            pro: "deepseek", proapi: "deepseek", codeapi: "deepseek", cds: "cds", free: "free", gemini: "gemini",
            gpro: "gemini", gneon: "gemini", gorch: "gemini", claude2: "claude2", local: "local", hermes: "deepseek"},
  };
  fs.writeFileSync(path.join(OFF, 'quota_data.js'), 'window.QUOTA = ' + JSON.stringify(QUOTA) + ';\n');
});
