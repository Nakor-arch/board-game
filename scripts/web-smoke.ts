/**
 * Vérification réelle de HexFight dans Chrome (CDP), à lancer à la main :
 *   npm run build && npx vite preview --port 4173 --strictPort &   puis
 *   npx vite-node scripts/web-smoke.ts -- http://localhost:4173/ sortie_dossier [x,y@attente_ms ...]
 * Charge #/hexfight, enregistre les erreurs de console et les requêtes en échec, exécute les clics
 * (coordonnées de la fenêtre 1280×720) et enregistre une capture après chacun.
 */
import { spawn } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';

const [, , base = 'http://localhost:4173/', out = 'smoke', ...clicks] = process.argv;
mkdirSync(out, { recursive: true });
const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const PORT = 9333;
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${PORT}`, '--window-size=1280,720', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--user-data-dir=' + out + '/profile', 'about:blank'], { stdio: 'ignore' });
let ws: WebSocket | undefined;
try {
  let targets: Array<{ type: string; webSocketDebuggerUrl: string }> = [];
  for (let i = 0; i < 50 && !targets.length; i++) { await sleep(200); try { targets = await (await fetch(`http://localhost:${PORT}/json`)).json(); } catch { /* pas prêt */ } }
  ws = new WebSocket(targets.find((t) => t.type === 'page')!.webSocketDebuggerUrl);
  await new Promise((r) => ws!.addEventListener('open', r, { once: true }));
  let id = 0;
  const pending = new Map<number, (v: any) => void>();
  const problems: string[] = [];
  ws.addEventListener('message', (m) => {
    const d = JSON.parse(String(m.data));
    if (d.id && pending.has(d.id)) { pending.get(d.id)!(d.result ?? d.error); pending.delete(d.id); return; }
    if (d.method === 'Runtime.consoleAPICalled' && ['error', 'assert'].includes(d.params.type)) problems.push('console: ' + d.params.args.map((a: any) => a.value ?? a.description).join(' '));
    if (d.method === 'Runtime.exceptionThrown') problems.push('exception: ' + d.params.exceptionDetails.text + ' ' + (d.params.exceptionDetails.exception?.description ?? ''));
    if (d.method === 'Network.responseReceived' && d.params.response.status >= 400) problems.push(`HTTP ${d.params.response.status} ${d.params.response.url}`);
    if (d.method === 'Network.loadingFailed') problems.push('réseau: ' + d.params.errorText + ' ' + (d.params.canceled ? '(annulé)' : ''));
  });
  const send = (method: string, params: object = {}) => new Promise<any>((res) => { const i = ++id; pending.set(i, res); ws!.send(JSON.stringify({ id: i, method, params })); });
  const evaluate = async (expr: string) => (await send('Runtime.evaluate', { expression: expr, returnByValue: true })).result?.value;
  const shot = async (name: string) => { const r = await send('Page.captureScreenshot', { format: 'png' }); writeFileSync(`${out}/${name}.png`, Buffer.from(r.data, 'base64')); };
  await send('Runtime.enable'); await send('Network.enable'); await send('Page.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });

  await send('Page.navigate', { url: base + '#/hexfight' });
  let ready = false;
  for (let i = 0; i < 100 && !ready; i++) { await sleep(300); ready = await evaluate(`!!document.querySelector('iframe')?.contentDocument?.querySelector('canvas')`); }
  console.log('canvas Godot présent :', ready, '— iframes :', await evaluate(`document.querySelectorAll('iframe').length`));
  await sleep(2500);
  await shot('00-setup');

  let n = 1;
  for (const c of clicks) {
    const [xy, wait = '800'] = c.split('@');
    const [x, y] = xy.split(',').map(Number);
    for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', buttons: type === 'mousePressed' ? 1 : 0, clickCount: 1 });
    await sleep(Number(wait));
    await shot(String(n++).padStart(2, '0') + `-clic-${x}-${y}`);
  }

  // Navigation : accueil puis retour
  await send('Runtime.evaluate', { expression: `location.hash = '#/'` });
  await sleep(600);
  console.log('après accueil, iframes :', await evaluate(`document.querySelectorAll('iframe').length`));
  await send('Runtime.evaluate', { expression: `location.hash = '#/hexfight'` });
  await sleep(3500);
  console.log('après retour, iframes :', await evaluate(`document.querySelectorAll('iframe').length`));
  await shot('99-retour');
  // Redimensionnement : le jeu garde son ratio 16/9 (bandes noires) ; juger sur les captures
  for (const [w, hgt] of [[800, 600], [1920, 1080]]) {
    await send('Emulation.setDeviceMetricsOverride', { width: w, height: hgt, deviceScaleFactor: 1, mobile: false });
    await sleep(3000);
    const r = await evaluate(`(() => { const c = document.querySelector('iframe').contentDocument.querySelector('canvas'); const b = c.getBoundingClientRect(); return [Math.round(b.width), Math.round(b.height)]; })()`);
    console.log(`fenêtre ${w}×${hgt} : capture resize-${w}x${hgt}.png (taille mesurée du canvas :`, r.join('×') + ')');
    await shot(`resize-${w}x${hgt}`);
  }
  console.log(problems.length ? 'PROBLÈMES :\n  ' + problems.join('\n  ') : 'aucune erreur de console ni requête en échec');
} finally {
  ws?.close();
  chrome.kill();
}
process.exit(0);
