// ponytail: helper for team.sh. Reads OpenCode --format json event lines. Never sees or prints API keys.
// usage: node team_lib.js filter            (stdin jsonl -> readable text on stdout)
//        node team_lib.js sum <log.jsonl>    -> "<cost> <in> <out> <cache_read> <steps> <sessionID>"
//        node team_lib.js today <spend.tsv>  -> "<cost_today> <requests_today>" (Perth date)
const fs = require('fs');
const [, , cmd, file] = process.argv;
const perthDate = () => new Date(Date.now() + 8 * 3600e3).toISOString().slice(0, 10);
const parse = l => { try { return JSON.parse(l); } catch { return null; } };
if (cmd === 'filter') {
  let buf = '';
  process.stdin.on('data', d => {
    buf += d; const lines = buf.split('\n'); buf = lines.pop();
    for (const l of lines) {
      const e = parse(l); if (!e) { if (l.trim()) console.log(l); continue; }
      const p = e.part || {};
      if (e.type === 'text' && p.text) console.log(p.text);
      else if (e.type === 'tool_use' || p.type === 'tool') console.log(`[tool] ${p.tool || ''} ${(p.state && p.state.title) || ''}`.trim());
      else if (e.type === 'error') console.log('[error] ' + JSON.stringify(e.error || e).slice(0, 400));
    }
  });
} else if (cmd === 'sum') {
  let cost = 0, i = 0, o = 0, cr = 0, n = 0, sid = '';
  for (const l of fs.readFileSync(file, 'utf8').split('\n')) {
    const e = parse(l); if (!e) continue;
    sid = sid || e.sessionID || '';
    const p = e.part || {};
    if (p.type === 'step-finish') { n++; cost += +p.cost || 0; const t = p.tokens || {}; i += t.input || 0; o += (t.output || 0) + (t.reasoning || 0); cr += (t.cache && t.cache.read) || 0; }
  }
  console.log(`${cost.toFixed(6)} ${i} ${o} ${cr} ${n} ${sid || '-'}`);
} else if (cmd === 'today') {
  const d = perthDate(); let c = 0, r = 0;
  if (fs.existsSync(file)) for (const l of fs.readFileSync(file, 'utf8').split('\n')) {
    const f = l.split('\t'); if (f[0] === d) { c += +f[2] || 0; r += +f[3] || 0; }
  }
  console.log(`${c.toFixed(6)} ${r}`);
} else { console.error('cmd: filter|sum|today'); process.exit(2); }
