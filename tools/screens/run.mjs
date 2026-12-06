// Screenshots of the web build against the Firebase emulators, with made-up data.
// Run inside: firebase emulators:exec --only auth,firestore "node tools/screens/run.mjs build/web tools/shots"
import http from 'node:http';
import { readFile, mkdir } from 'node:fs/promises';
import path from 'node:path';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, setDoc, Timestamp } from 'firebase/firestore';
import { chromium } from 'playwright';

const [webDir = 'build/web', outDir = 'tools/shots'] = process.argv.slice(2);
await mkdir(outDir, { recursive: true });

// ---------------------------------------------------------------- people
const PASS = 'demo-pass-123';
async function signUp(username) {
  const r = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email: `${username}@app.fibrocoirproducts.com`, password: PASS, returnSecureToken: true }),
  });
  const j = await r.json();
  if (!j.localId) throw new Error('signUp failed: ' + JSON.stringify(j));
  return j.localId;
}
const people = {
  boss: { name: 'Shree Vignesh', role: 'admin', perms: {} },
  op: { name: 'Selvarani', role: 'user', perms: { ec: 'enter' } },
  qc: { name: 'Head QC', role: 'user', perms: { ec: 'manage', husk: 'view' } },
  sup: { name: 'Supervisor', role: 'user', perms: { ec: 'both' } },
  appa: { name: 'A. Tamilselvan', role: 'user', perms: { ec: 'view', husk: 'view', fuel: 'view', stock: 'view', attendance: 'view' } },
  driver: { name: 'Velingiri', role: 'user', perms: { husk: 'enter', fuel: 'enter' } },
};
const uid = {};
for (const u of Object.keys(people)) uid[u] = await signUp(u);

// ---------------------------------------------------------------- data
const env = await initializeTestEnvironment({ projectId: 'demo-fcp', firestore: { host: '127.0.0.1', port: 8080 } });
const IST = 5.5 * 3600e3;
const istNow = new Date(Date.now() + IST);
const ymd = (d) => d.toISOString().slice(0, 10);
const today = ymd(istNow);
let seed = 7;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
const yards = ['Balan Kulivaial Yard 1', 'Balan Kulivaial Yard 2', 'Balan Kannimula Valial Yard', 'Balan Mango Trees Yard', 'Balan L Bed'];
const conds = ['Dry', 'Half dry', 'Half dry — from the kumi', 'Wet'];
const limits = { Belt: 0.7, Block: 1.1, Yard: 0.3 };

await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  for (const [u, p] of Object.entries(people)) {
    await setDoc(doc(db, 'users', uid[u]), { username: u, name: p.name, role: p.role, active: true, perms: p.perms, createdAt: Timestamp.now() });
  }
  await setDoc(doc(db, 'users', await signUp('ravi')), { username: 'ravi', name: 'Ravi', role: 'user', active: false, perms: { ec: 'enter' } });
  await setDoc(doc(db, 'config/setup'), { done: true, at: Timestamp.now(), by: uid.boss });
  await setDoc(doc(db, 'config/ec'), { limits, yards, conditions: conds, grids: { 'Balan Mango Trees Yard': { rows: 5, cols: 10 }, 'Balan L Bed': { rows: 3, cols: 6 } } });
  await setDoc(doc(db, 'ec_yards/Balan Mango Trees Yard'), { yard: 'Balan Mango Trees Yard', round: 2, note: 'sprayed water', by: uid.op, byName: 'Selvarani', at: Timestamp.now() });
  await setDoc(doc(db, 'config/daily'), { date: today, text: 'Good work today, everyone. From tomorrow every EC reading goes into the new app, not the form.', author: 'Shree', by: uid.boss });
  let n = 0;
  for (let back = 9; back >= 0; back--) {
    const day = ymd(new Date(istNow.getTime() - back * 86400e3));
    const count = back === 0 ? 9 : 7 + Math.floor(rnd() * 6);
    let minute = 8 * 60 + 30;
    for (let i = 0; i < count; i++) {
      minute += 20 + Math.floor(rnd() * 40);
      if (back === 0 && minute > istNow.getUTCHours() * 60 + istNow.getUTCMinutes()) minute = 9 * 60 + i * 7;
      const point = i % 4 === 0 || i % 4 === 2 ? 'Belt' : i % 4 === 1 ? 'Block' : 'Yard';
      const base = point === 'Belt' ? 0.6 : point === 'Block' ? 0.98 : 0.24;
      const ec = Math.round((base + (rnd() - 0.42) * (point === 'Yard' ? 0.16 : 0.24)) * 100) / 100;
      const who = rnd() < 0.7 ? 'op' : 'qc';
      const yard = point === 'Yard' ? yards[Math.floor(rnd() * yards.length)] : '';
      const hh = String(Math.floor(minute / 60) % 24).padStart(2, '0'), mm = String(minute % 60).padStart(2, '0');
      await setDoc(doc(db, 'ec_readings', `seed${++n}`), {
        date: day, time: `${hh}:${mm}`, sampleNo: String(i + 1), point, yard,
        condition: point === 'Yard' ? conds[Math.floor(rnd() * conds.length)] : '',
        ec, limit: limits[point], by: uid[who], byName: people[who].name,
        at: Timestamp.fromMillis(Date.parse(`${day}T${hh}:${mm}:00Z`) - IST),
      });
    }
  }
  // a yard map: Mango Trees, 5 x 10 squares, round 1 three days ago, water spray, round 2 since
  for (let back = 3; back >= 0; back--) {
    const day = ymd(new Date(istNow.getTime() - back * 86400e3));
    const round = back >= 2 ? 1 : 2;
    for (let k = 0; k < 14; k++) {
      const r = Math.floor(rnd() * 5), c = Math.floor(rnd() * 10);
      const hot = (r <= 1 && c >= 6);   // one wet corner
      const base = round === 1 ? (hot ? 0.42 : 0.29) : (hot ? 0.31 : 0.22);
      const ec = Math.round((base + (rnd() - 0.5) * 0.08) * 100) / 100;
      const mm = 10 + k * 3;
      await setDoc(doc(db, 'ec_readings', `map${back}_${k}`), {
        date: day, time: `${String(9 + Math.floor(mm / 60)).padStart(2, '0')}:${String(mm % 60).padStart(2, '0')}`,
        sampleNo: String(100 + k), point: 'Yard', yard: 'Balan Mango Trees Yard', condition: 'Half dry',
        round, section: String.fromCharCode(65 + r) + (c + 1), note: round === 2 && k === 0 ? 'after water spray' : '',
        ec, limit: 0.3, by: uid.op, byName: 'Selvarani', at: Timestamp.fromMillis(Date.parse(`${day}T09:${String(mm % 60).padStart(2, '0')}:00Z`) - IST),
      });
      n++;
    }
  }
  console.log('seeded', n, 'readings, today', today);
});

// ---------------------------------------------------------------- web server
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf', '.css': 'text/css', '.ico': 'image/x-icon' };
const server = http.createServer(async (req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (p.endsWith('/')) p += 'index.html';
  let file = path.join(webDir, p);
  let body;
  try { body = await readFile(file); } catch { file = path.join(webDir, 'index.html'); body = await readFile(file); }
  res.writeHead(200, { 'content-type': types[path.extname(file)] || 'application/octet-stream' });
  res.end(body);
}).listen(5055);

// ---------------------------------------------------------------- screenshots
const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
const shots = [
  ['01-login', 'demo=none', 'desk'],
  ['02-dashboard', 'demo=boss', 'desk'],
  ['03-ec-overview-hall', 'demo=boss&page=ec&tab=overview&range=week', 'desk'],
  ['04-ec-overview-yards', 'demo=boss&page=ec&tab=overview&range=week&area=yards', 'desk'],
  ['05-ec-entry', 'demo=qc&page=ec&tab=entry', 'desk'],
  ['06-ec-readings', 'demo=boss&page=ec&tab=readings&range=week', 'desk'],
  ['07-ec-settings', 'demo=boss&page=ec&tab=settings', 'desk'],
  ['08-users', 'demo=boss&page=users', 'desk'],
  ['09-coming-husk', 'demo=boss&page=husk', 'desk'],
  ['10-account', 'demo=appa&page=account', 'desk'],
  ['11-login-phone', 'demo=none', 'phone'],
  ['12-ec-entry-phone', 'demo=op&page=ec', 'phone'],
  ['13-dashboard-phone', 'demo=appa', 'phone'],
  ['14-ec-overview-phone', 'demo=appa&page=ec&range=week', 'phone'],
  ['15-tablet-readings', 'demo=qc&page=ec&tab=readings&range=week', 'tablet'],
  ['16-daily-message', 'demo=op&daily=on', 'phone'],
  ['21-yard-map', 'demo=boss&page=ec&tab=overview&range=week&area=yards&yard=Balan Mango Trees Yard', 'desk'],
  ['22-yard-map-phone', 'demo=appa&page=ec&range=week&area=yards&yard=Balan Mango Trees Yard', 'phone'],
  ['23-entry-square-phone', 'demo=op&page=ec&pickyard=Balan Mango Trees Yard', 'phone'],
  ['24-settings-yards', 'demo=boss&page=ec&tab=settings', 'desk'],
  ['17-dark-dashboard', 'demo=boss&theme=dark', 'desk'],
  ['18-dark-ec-yards', 'demo=boss&theme=dark&page=ec&tab=overview&range=week&area=yards', 'desk'],
  ['19-dark-entry-phone', 'demo=op&theme=dark&page=ec', 'phone'],
  ['20-dark-login-phone', 'demo=none&theme=dark', 'phone'],
];
const sizes = { desk: { width: 1440, height: 900 }, phone: { width: 412, height: 915 }, tablet: { width: 900, height: 1200 } };
const problems = [];
for (const [name, query, size] of shots) {
  const ctx = await browser.newContext({ viewport: sizes[size], deviceScaleFactor: 1, isMobile: size === 'phone', hasTouch: size === 'phone' });
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error') problems.push(`${name}: ${m.text()}`); });
  page.on('pageerror', (e) => problems.push(`${name}: ${e.message}`));
  await page.goto(`http://localhost:5055/?${query}`, { waitUntil: 'load' });
  try { await page.waitForSelector('flutter-view, flt-glass-pane', { timeout: 30000 }); } catch { problems.push(`${name}: no flutter view`); }
  await page.waitForTimeout(6000);
  await page.screenshot({ path: path.join(outDir, `${name}.png`) });
  console.log('shot', name);
  await ctx.close();
}
await browser.close();
server.close();
await env.cleanup();
if (problems.length) console.log('\nBrowser errors:\n' + [...new Set(problems)].slice(0, 40).join('\n'));
