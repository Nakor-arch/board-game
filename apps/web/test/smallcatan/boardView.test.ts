// @vitest-environment jsdom
import { describe, it, expect, vi } from 'vitest';
import { newGame, placementSpots, tileOptions, viewFor } from '@boardgame/engine';
import { hexToPixel, renderBoard } from '../../src/games/smallcatan/boardView';
import { showSetup } from '../../src/games/smallcatan/setup';

const two = () => newGame({ seed: 1, players: [{ id: 'a', name: 'A', isAI: false }, { id: 'b', name: 'B', isAI: true }] });
const svgEl = () => document.createElementNS('http://www.w3.org/2000/svg', 'svg');

describe('boardView', () => {
  it('hexToPixel : origine et distance entre voisins', () => {
    expect(hexToPixel({ q: 0, r: 0 }, 10)).toEqual({ x: 0, y: 0 });
    const a = hexToPixel({ q: 0, r: 0 }, 10), b = hexToPixel({ q: 1, r: 0 }, 10);
    expect(Math.hypot(b.x - a.x, b.y - a.y)).toBeCloseTo(10 * Math.sqrt(3));
  });
  it('dessine la grille 10×10 : 2 cases posées et 98 cases vides', () => {
    const svg = svgEl();
    renderBoard(svg, viewFor(two(), 'a'), { onHexClick: () => {} });
    expect(svg.querySelectorAll('polygon[data-terrain]').length).toBe(2);
    expect(svg.querySelectorAll('polygon.ghost').length).toBe(98);
    expect(svg.querySelectorAll('polygon[data-owner="a"]').length).toBe(1);
  });
  it('met en avant les emplacements de pose et les rend cliquables', () => {
    const s = two(); const v = viewFor(s, 'a'); const spots = placementSpots(v.tiles, v.cols, v.rows);
    const svg = svgEl(); const onHexClick = vi.fn();
    renderBoard(svg, v, { onHexClick, spots });
    const polys = svg.querySelectorAll('polygon.spot');
    expect(polys.length).toBe(spots.length);
    const first = polys[0] as unknown as HTMLElement;
    first.dispatchEvent(new Event('click'));
    expect(onHexClick).toHaveBeenCalledWith({ q: Number(first.getAttribute('data-q')), r: Number(first.getAttribute('data-r')) });
    expect(spots.some((sp) => sp.q === Number(first.getAttribute('data-q')) && sp.r === Number(first.getAttribute('data-r')))).toBe(true);
  });
  it('les cases vides non proposées ne réagissent pas au clic', () => {
    const svg = svgEl(); const onHexClick = vi.fn();
    renderBoard(svg, viewFor(two(), 'a'), { onHexClick });
    (svg.querySelector('polygon.ghost') as unknown as HTMLElement).dispatchEvent(new Event('click'));
    expect(onHexClick).not.toHaveBeenCalled();
  });
  it('à l’étape de conquête : cases prenables en vert, les autres grisées', () => {
    const s = two(); s.phase = 'conquest'; s.players[0].troopsInReserve = 3;
    s.tiles.push({ hex: { q: 2, r: 2 }, terrain: 'forest', owner: null, troops: 0, declined: false });
    const v = viewFor(s, 'a'); const opts = tileOptions(v);
    expect(opts.length).toBe(1);
    const svg = svgEl();
    renderBoard(svg, v, { onHexClick: () => {}, options: opts, greyInactive: true });
    expect(svg.querySelectorAll('polygon.opt-take').length).toBe(1);
    expect(svg.querySelectorAll('polygon.inactive').length).toBe(1); // la case de départ adverse
  });
});

describe('cadres de couleur par joueur', () => {
  it('chaque case possédée a un cadre à la couleur de son joueur, différente d’un joueur à l’autre', () => {
    const svg = svgEl();
    renderBoard(svg, viewFor(two(), 'a'), { onHexClick: () => {} });
    const frames = [...svg.querySelectorAll('polygon.frame')];
    expect(frames.length).toBe(2);
    const colors = frames.map((f) => f.getAttribute('fill'));
    expect(colors[0]).toBeTruthy();
    expect(colors[0]).not.toBe(colors[1]);
    expect(frames.map((f) => f.getAttribute('data-frame-owner')).sort()).toEqual(['a', 'b']);
  });
  it('une case neutre n’a pas de cadre', () => {
    const s = two(); s.tiles.push({ hex: { q: 2, r: 2 }, terrain: 'forest', owner: null, troops: 0, declined: false });
    const svg = svgEl();
    renderBoard(svg, viewFor(s, 'a'), { onHexClick: () => {} });
    expect(svg.querySelectorAll('polygon.frame').length).toBe(2);
    expect(svg.querySelectorAll('polygon[data-terrain]').length).toBe(3);
  });
});

describe('setup', () => {
  it('renvoie le nom et le nombre d’IA, sans niveau de difficulté', () => {
    const root = document.createElement('div');
    const onStart = vi.fn();
    showSetup(root, onStart);
    expect(root.querySelector('#setup-difficulty')).toBeNull();
    (root.querySelector('#setup-ai') as HTMLSelectElement).value = '3';
    root.querySelector('form')!.dispatchEvent(new Event('submit', { cancelable: true }));
    expect(onStart).toHaveBeenCalledWith(expect.objectContaining({ aiCount: 3 }));
  });
});
