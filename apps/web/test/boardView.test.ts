// @vitest-environment jsdom
import { describe, it, expect, vi } from 'vitest';
import { newGame, tileOptions, viewFor } from '@boardgame/engine';
import { hexToPixel, renderBoard } from '../src/boardView';
import { showSetup } from '../src/setup';

describe('boardView', () => {
  it('hexToPixel : origine et distance entre voisins', () => {
    expect(hexToPixel({ q: 0, r: 0 }, 10)).toEqual({ x: 0, y: 0 });
    const a = hexToPixel({ q: 0, r: 0 }, 10), b = hexToPixel({ q: 1, r: 0 }, 10);
    expect(Math.hypot(b.x - a.x, b.y - a.y)).toBeCloseTo(10 * Math.sqrt(3));
  });
  it('rend 61 cases, propriétaire et clic', () => {
    const s = newGame({ seed: 1, difficulty: 'normal', players: [{ id: 'a', name: 'A', isAI: false }, { id: 'b', name: 'B', isAI: true }] });
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    const onClick = vi.fn();
    renderBoard(svg, viewFor(s, 'a'), onClick);
    const polys = svg.querySelectorAll('polygon');
    expect(polys.length).toBe(61);
    expect(svg.querySelectorAll('polygon[data-owner="a"]').length).toBe(1);
    (polys[3] as unknown as HTMLElement).dispatchEvent(new Event('click'));
    expect(onClick).toHaveBeenCalledWith(s.tiles[3].hex);
  });
});

describe('brouillard et actions sur le plateau', () => {
  const mk = () => {
    const s = newGame({ seed: 1, difficulty: 'normal', players: [{ id: 'a', name: 'A', isAI: false }, { id: 'b', name: 'B', isAI: true }] });
    s.players[0].troopsInReserve = 3;
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    const v = viewFor(s, 'a');
    renderBoard(svg, v, () => {}, null, tileOptions(v));
    return { svg, v };
  };
  it('les cases inconnues sont grisées avec un point d’interrogation et sans terrain', () => {
    const { svg } = mk();
    const hidden = svg.querySelectorAll('polygon[data-known="hidden"]');
    expect(hidden.length).toBeGreaterThan(40);
    for (const p of hidden) { expect(p.getAttribute('data-terrain')).toBeNull(); expect(p.classList.contains('inactive')).toBe(true); }
    expect([...svg.querySelectorAll('text')].some((t) => t.textContent === '?')).toBe(true);
  });
  it('les cases prenables sont mises en avant, les autres sont grisées', () => {
    const { svg, v } = mk();
    expect(svg.querySelectorAll('polygon.opt-take').length).toBe(tileOptions(v).length);
    expect(svg.querySelectorAll('polygon.opt-take').length).toBeGreaterThan(0);
    expect(svg.querySelectorAll('polygon.inactive').length).toBe(61 - 1 - svg.querySelectorAll('polygon.opt-take').length);
  });
});

describe('setup', () => {
  it('propose 4 niveaux et renvoie les choix', () => {
    const root = document.createElement('div');
    const onStart = vi.fn();
    showSetup(root, onStart);
    const diff = root.querySelector('#setup-difficulty') as HTMLSelectElement;
    expect([...diff.options].map((o) => o.value)).toEqual(['easy', 'normal', 'fast', 'hardcore']);
    diff.value = 'hardcore';
    (root.querySelector('#setup-ai') as HTMLSelectElement).value = '3';
    root.querySelector('form')!.dispatchEvent(new Event('submit', { cancelable: true }));
    expect(onStart).toHaveBeenCalledWith(expect.objectContaining({ difficulty: 'hardcore', aiCount: 3 }));
  });
});
