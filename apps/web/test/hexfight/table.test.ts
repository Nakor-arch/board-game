import { describe, it, expect, vi } from 'vitest';
import { CARDS } from '@boardgame/hexfight';
import { PEOPLE_IDS } from '@boardgame/shared';
import { sectorsFor, TABLE_ART } from '../../src/games/hexfight/tableLayout';
import { AMBIENT, ambientEl, particlesFor } from '../../src/games/hexfight/ambient';
// @ts-ignore : pas de types Node dans le projet web ; lecture du CSS réel pour vérifier les 6 styles de peuple
import { existsSync, readFileSync } from 'node:fs';
import { renderGame } from '../../src/games/hexfight/hud';
import { mk, mkState, v } from './helpers';

const ui = () => ({ mode: { kind: 'idle' as const }, error: '', secondsLeft: 20, onAction: vi.fn(), onMode: vi.fn(), onBlocked: vi.fn(), onReplay: vi.fn() });
const render = (n: number) => {
  const s = mkState(n);
  s.players.forEach((p, i) => { if (i > 0) p.hand = ['colosse', 'capitaine', 'geant'].slice(0, i + 1); });
  const root = document.createElement('div');
  renderGame(root, v(s), ui());
  return { root, s };
};

describe('table HexFight', () => {
  it('sièges selon le nombre d’adversaires', () => {
    const pos = (n: number) => [...render(n).root.querySelectorAll('.hf-seat')].map((e) => ['top', 'left', 'right'].find((c) => e.classList.contains(c)));
    expect(pos(2)).toEqual(['top']);
    expect(pos(3)).toEqual(['left', 'right']);
    expect(pos(4)).toEqual(['top', 'left', 'right']);
  });
  it('un dos de carte par carte adverse, sans aucun id de carte adverse', () => {
    const { root, s } = render(3);
    for (const [i, p] of s.players.entries()) {
      if (i === 0) continue;
      expect(root.querySelectorAll(`.hf-seat[data-player="${p.id}"] .hf-back`)).toHaveLength(p.hand.length);
    }
    expect([...root.querySelectorAll('.hf-seat')].map((e) => e.innerHTML).join('')).not.toMatch(/colosse|capitaine|geant|Colosse|Capitaine|Géant/);
  });
  it('les joueurs des bords posent leurs serviteurs sur leur côté de table, pas dans leur siège', () => {
    const s = mkState(4);
    s.players[1].board = [mk(11)]; s.players[2].board = [mk(12)]; s.players[3].board = [mk(13)];
    const root = document.createElement('div');
    renderGame(root, v(s), ui());
    expect(root.querySelector('.hf-seat.top .hf-minion[data-uid="11"]')).not.toBeNull();
    expect(root.querySelector('.hf-lane.left .hf-minion[data-uid="12"]')).not.toBeNull();
    expect(root.querySelector('.hf-lane.right .hf-minion[data-uid="13"]')).not.toBeNull();
    expect(root.querySelector('.hf-seat.left .hf-minion, .hf-seat.right .hf-minion')).toBeNull();
    expect(root.querySelector('.hf-table')!.classList.contains('sides')).toBe(true);
    const two = document.createElement('div');
    renderGame(two, v(mkState(2)), ui());
    expect(two.querySelector('.hf-table')!.classList.contains('sides')).toBe(false);
    expect(two.querySelector('.hf-lane')).toBeNull();
  });
  it('éventail de ma main : --i et --n', () => {
    const { root, s } = render(2);
    const cards = [...root.querySelectorAll<HTMLElement>('.hf-hand .hf-card')];
    expect(cards).toHaveLength(s.players[0].hand.length);
    cards.forEach((c, i) => {
      expect(c.getAttribute('style')).toContain(`--i:${i}`);
      expect(c.getAttribute('style')).toContain(`--n:${cards.length}`);
    });
  });
  it('chaque carte a une zone d’illustration ; pile de deck affichée', () => {
    const { root } = render(2);
    for (const c of root.querySelectorAll('.hf-hand .hf-card')) expect(c.querySelector('.hf-art img')).not.toBeNull();
    expect(root.querySelector('.hf-deck b')!.textContent).toMatch(/^\d+$/);
    expect(Object.keys(CARDS).length).toBeGreaterThan(0);
  });

  it('la table ronde a un secteur par joueur, au style de son peuple', () => {
    const s = mkState(4, ['orques', 'nains', 'sylvains', 'marchands']);
    const root = document.createElement('div');
    renderGame(root, v(s), ui());
    const sector = (cls: string) => root.querySelector(`.hf-sector.${cls}`)!.getAttribute('data-people');
    expect(sector('mine')).toBe('orques');
    expect(sector('top')).toBe('nains');
    expect(sector('left')).toBe('sylvains');
    expect(sector('right')).toBe('marchands');
    expect(root.querySelectorAll('.hf-sector')).toHaveLength(4);
    for (const l of ['.hf-shadow', '.hf-surface', '.hf-rim']) expect(root.querySelector(`.hf-disc ${l}`), l).not.toBeNull();
    expect(root.querySelector('.hf-seat.left')!.getAttribute('data-people')).toBe('sylvains');
    expect(root.querySelector('.hf-lane.right')!.getAttribute('data-people')).toBe('marchands');
    expect(root.querySelector('.hf-mine')!.getAttribute('data-people')).toBe('orques');
  });
  it('2 joueurs : moitié haute et moitié basse ; 3 joueurs : trois tiers', () => {
    const root = document.createElement('div');
    renderGame(root, v(mkState(2)), ui());
    expect([...root.querySelectorAll('.hf-sector')].map((z) => z.className.replace('hf-sector ', ''))).toEqual(['mine', 'top']);
    const three = document.createElement('div');
    renderGame(three, v(mkState(3, ['orques', 'nains', 'sylvains'])), ui());
    expect([...three.querySelectorAll('.hf-sector')].map((z) => z.className.replace('hf-sector ', ''))).toEqual(['mine', 'left', 'right']);
  });
  it('les secteurs couvrent le cercle sans trou ni chevauchement (2, 3, 4 joueurs)', () => {
    for (const n of [2, 3, 4]) {
      const secs = sectorsFor(n);
      expect(secs.reduce((a, x) => a + x.width, 0), `n=${n}`).toBe(360);
      const covered = new Set<number>();
      for (const x of secs) for (let d = 0; d < x.width; d++) { const a = (x.start + d) % 360; expect(covered.has(a), `${n}:${a}`).toBe(false); covered.add(a); }
      expect(covered.size).toBe(360);
      expect(secs.find((x) => x.pos === 'mine')!.start + secs.find((x) => x.pos === 'mine')!.width / 2).toBe(180);
    }
  });
  it('les images de la table existent dans public/art/table', () => {
    for (const f of ['surface', 'rim', 'shadow', 'room']) expect(existsSync(`apps/web/public/art/table/${f}.webp`), f).toBe(true);
  });
  it('le CSS définit un style pour chacun des 6 peuples', () => {
    const css: string = readFileSync('apps/web/src/style.css', 'utf8');
    for (const id of PEOPLE_IDS) {
      expect(css, id).toContain(`[data-people="${id}"]`);
      expect(css, id).toContain(`/art/tables/${id}.webp`);
    }
  });

  describe('ambiance', () => {
    it('chaque secteur a sa couche de particules, au peuple du joueur, sans effet sur les clics', () => {
      const root = document.createElement('div');
      renderGame(root, v(mkState(4, ['orques', 'nains', 'sylvains', 'marchands'])), ui());
      const layers = [...root.querySelectorAll('.hf-ambient')];
      expect(layers.map((l) => l.getAttribute('data-people'))).toEqual(['orques', 'sylvains', 'nains', 'marchands']);
      for (const l of layers) expect(l.querySelectorAll('.hf-p').length).toBeGreaterThan(3);
    });
    it('positions déterministes, toutes dans le disque du dessus, et nombre proportionnel au secteur', () => {
      const R = (TABLE_ART.surface / TABLE_ART.canvas) * 100;
      for (const people of Object.keys(AMBIENT) as Array<keyof typeof AMBIENT>) {
        const sec = { pos: 'left' as const, start: 225, width: 90 };
        const a = particlesFor(people, sec);
        expect(particlesFor(people, sec)).toEqual(a);
        expect(a).toHaveLength(12); // 16 × 90/120
        for (const p of a) expect(Math.hypot(p.left - 50, p.top - 50), people).toBeLessThanOrEqual(R);
      }
      expect(particlesFor('nains', { pos: 'mine', start: 90, width: 180 })).toHaveLength(24);
    });
    it('densité 0 : aucune particule', () => {
      expect(ambientEl('nains', { pos: 'top', start: 270, width: 180 }, 0, 0).querySelectorAll('.hf-p')).toHaveLength(0);
    });
    it('la phase suit l’horloge : le redessin ne relance pas l’animation à zéro', () => {
      const sec = { pos: 'top' as const, start: 270, width: 180 };
      const delay = (now: number) => (ambientEl('orques', sec, now).querySelector('.hf-p') as HTMLElement).style.animationDelay;
      const dur = (ambientEl('orques', sec, 0).querySelector('.hf-p') as HTMLElement).style.animationDuration;
      expect(delay(0)).toMatch(/^-\d+ms$/);
      expect(delay(1000)).not.toBe(delay(0));
      expect(delay(parseInt(dur))).toBe(delay(0)); // une période plus tard : même phase
    });
    it('le CSS définit la forme des 6 peuples et coupe l’ambiance si le mouvement est réduit', () => {
      const css: string = readFileSync('apps/web/src/style.css', 'utf8');
      for (const id of PEOPLE_IDS) expect(css, id).toContain(`.hf-ambient[data-people="${id}"] .hf-p`);
      expect(css).toMatch(/prefers-reduced-motion: reduce\) \{ \.hf-ambient \{ display:none/);
    });
  });

  it('bas d’écran : médaillon, nom et deck à gauche ; phases et main au centre ; pouvoir et action à droite', () => {
    const s = mkState(2, ['nains', 'orques']); s.players[0].armor = 2;
    const root = document.createElement('div');
    renderGame(root, v(s), ui());
    const left = root.querySelector('.hf-dock-left')!, center = root.querySelector('.hf-dock-center')!, right = root.querySelector('.hf-dock-right')!;
    expect(left.querySelector('.hf-medal[data-player="human"]')).not.toBeNull();
    expect(left.querySelector('.hf-badge.hp')!.textContent).toBe('♥30');
    expect(left.querySelector('.hf-badge.mana')!.textContent).toMatch(/^\d+\/\d+$/);
    expect(left.querySelector('.hf-badge.armor')!.textContent).toBe('🛡2');
    expect(left.querySelector('.hf-me-name')!.textContent).toMatch(/Moi.*Nains/);
    expect(left.querySelector('.hf-deck')).not.toBeNull();
    expect(center.querySelector('.hf-phasebar #timer')).not.toBeNull();
    expect(center.querySelectorAll('.hf-hand .hf-card').length).toBeGreaterThan(0);
    expect(right.querySelector('#hero-power')).not.toBeNull();
    expect(right.querySelector('#next-step')).not.toBeNull();
    // ordre gauche → centre → droite
    const order = [...root.querySelector('.hf-dock')!.children];
    expect(order).toEqual([left, center, right]);
  });
  it('sans armure, pas de pastille d’armure ; le médaillon reste cliquable comme cible', () => {
    const root = document.createElement('div');
    renderGame(root, v(mkState(2)), ui());
    expect(root.querySelector('.hf-badge.armor')).toBeNull();
    expect(root.querySelector('.hf-medal')!.getAttribute('role')).toBe('button');
  });

  it('pas de tremblement : le survol ne déplace rien, la table est inerte pendant la lecture, les nombres flottants n’animent pas la mise en page', () => {
    const css: string = readFileSync('apps/web/src/style.css', 'utf8');
    expect(css).not.toMatch(/\.hf-minion[^{]*:hover\s*\{[^}]*transform/);
    expect(css).toMatch(/\.hf-game\.locked \.hf-table \{ pointer-events:none/);
    expect(css).not.toMatch(/@keyframes hf-float[^\n]*margin/);
    expect(css).toMatch(/\.hf-creature \{ pointer-events:none/);
  });
});
