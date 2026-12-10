import { describe, it, expect, vi } from 'vitest';
import { CARDS } from '@boardgame/hexfight';
import { PEOPLE_IDS } from '@boardgame/shared';
// @ts-ignore : pas de types Node dans le projet web ; lecture du CSS réel pour vérifier les 6 styles de peuple
import { readFileSync } from 'node:fs';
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

  it('chaque côté de table prend le style du peuple assis de ce côté', () => {
    const s = mkState(4, ['orques', 'nains', 'sylvains', 'marchands']);
    const root = document.createElement('div');
    renderGame(root, v(s), ui());
    const zone = (cls: string) => root.querySelector(`.hf-zone.${cls}`)!.getAttribute('data-people');
    expect(zone('mine')).toBe('orques');
    expect(zone('top')).toBe('nains');
    expect(zone('left')).toBe('sylvains');
    expect(zone('right')).toBe('marchands');
    expect(root.querySelectorAll('.hf-zone')).toHaveLength(4);
    expect(root.querySelector('.hf-seat.left')!.getAttribute('data-people')).toBe('sylvains');
    expect(root.querySelector('.hf-lane.right')!.getAttribute('data-people')).toBe('marchands');
    expect(root.querySelector('.hf-mine')!.getAttribute('data-people')).toBe('orques');
  });
  it('2 joueurs : zone du haut et la mienne seulement', () => {
    const root = document.createElement('div');
    renderGame(root, v(mkState(2)), ui());
    expect([...root.querySelectorAll('.hf-zone')].map((z) => z.className.replace('hf-zone ', ''))).toEqual(['top', 'mine']);
  });
  it('le CSS définit un style pour chacun des 6 peuples', () => {
    const css: string = readFileSync('apps/web/src/style.css', 'utf8');
    for (const id of PEOPLE_IDS) {
      expect(css, id).toContain(`[data-people="${id}"]`);
      expect(css, id).toContain(`/art/tables/${id}.webp`);
    }
  });
});
