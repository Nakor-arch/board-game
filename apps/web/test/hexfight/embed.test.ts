import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { MISSING_MESSAGE, hexfightUrl, mountEmbed, probeExport } from '../../src/games/hexfight/embed';
import { GAMES } from '../../src/games/registry';
import { startRouter } from '../../src/router';

const GODOT_PAGE = '<html><script>const GODOT_CONFIG = {};</script></html>';
const ok = (type = 'text/html', body = GODOT_PAGE) => vi.fn(async () => new Response(body, { status: 200, headers: { 'content-type': type } })) as unknown as typeof fetch;
const notFound = vi.fn(async () => new Response(null, { status: 404 })) as unknown as typeof fetch;
const broken = vi.fn(async () => { throw new Error('réseau'); }) as unknown as typeof fetch;
const settle = () => new Promise((r) => setTimeout(r, 0));

describe('HexFight : export Web de Godot', () => {
  it('adresse avec ou sans barre finale, sous-dossier compris', () => {
    expect(hexfightUrl('/')).toBe('/hexfight/index.html');
    expect(hexfightUrl('/jeux/')).toBe('/jeux/hexfight/index.html');
    expect(hexfightUrl('/jeux')).toBe('/jeux/hexfight/index.html');
  });
  it('sonde : seule la page de l\'export est acceptée', async () => {
    expect(await probeExport('/x', ok())).toBe(true);
    // repli SPA du serveur de dev : 200 en HTML, mais c'est la page du site, pas l'export
    expect(await probeExport('/x', ok('text/html', '<html><div id="app"></div></html>'))).toBe(false);
    expect(await probeExport('/x', notFound)).toBe(false);
    expect(await probeExport('/x', broken)).toBe(false);
  });
  it('export présent : une iframe vers le bon fichier', async () => {
    const root = document.createElement('div');
    mountEmbed(root, { base: '/jeux/', fetchFn: ok() });
    await settle();
    const f = root.querySelectorAll('iframe');
    expect(f).toHaveLength(1);
    expect(f[0].getAttribute('src')).toBe('/jeux/hexfight/index.html');
    expect(f[0].getAttribute('title')).toBe('HexFight');
    expect(f[0].getAttribute('allow')).toBe('fullscreen');
  });
  it('export absent ou injoignable : message avec la commande, aucune iframe', async () => {
    for (const fetchFn of [notFound, broken]) {
      const root = document.createElement('div');
      mountEmbed(root, { fetchFn });
      await settle();
      expect(root.querySelector('iframe')).toBeNull();
      expect(root.textContent).toBe(MISSING_MESSAGE);
      expect(root.textContent).toContain('npm run godot:web');
    }
  });
  it('nettoyage avant la fin de la sonde : rien n\'est ajouté ensuite ; après : iframe retirée', async () => {
    const early = document.createElement('div');
    mountEmbed(early, { fetchFn: ok() })();
    await settle();
    expect(early.childElementCount).toBe(0);
    const late = document.createElement('div');
    const stop = mountEmbed(late, { fetchFn: ok() });
    await settle();
    expect(late.querySelector('iframe')).not.toBeNull();
    stop();
    expect(late.childElementCount).toBe(0);
  });
  it('deux montages successifs dans le même conteneur : une seule iframe', async () => {
    const root = document.createElement('div');
    const a = mountEmbed(root, { fetchFn: ok() });
    await settle();
    a();
    mountEmbed(root, { fetchFn: ok() });
    await settle();
    expect(root.querySelectorAll('iframe')).toHaveLength(1);
  });
});

describe('routeur avec HexFight', () => {
  beforeEach(() => { location.hash = ''; vi.stubGlobal('fetch', ok()); });
  afterEach(() => vi.unstubAllGlobals());
  const go = (hash: string) => { location.hash = hash; window.dispatchEvent(new Event('hashchange')); };

  it('aller, revenir à l\'accueil, y retourner, passer à SmallCatan : jamais plus d\'une iframe', async () => {
    const root = document.createElement('div');
    document.body.append(root);
    const stop = startRouter(root, GAMES);
    const count = () => root.querySelectorAll('iframe').length;
    go('#/hexfight'); await settle();
    expect(count()).toBe(1);
    go('#/'); await settle();
    expect(count()).toBe(0);
    expect(root.querySelector('.home')).not.toBeNull();
    go('#/hexfight'); await settle();
    expect(count()).toBe(1);
    go('#/smallcatan'); await settle();
    expect(count()).toBe(0);
    go('#/hexfight'); go('#/'); await settle();
    expect(count()).toBe(0);
    stop();
    root.remove();
  });
});
