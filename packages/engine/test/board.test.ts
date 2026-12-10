import { describe, it, expect } from 'vitest';
import { boardSize, buildPiles, fromOffset, hexDistance, hexKey, inBounds, neighbors, placementSpots, startHexes, toOffset } from '../src/board';

describe('grille', () => {
  it('neighbors donne 6 voisins distincts', () => {
    expect(new Set(neighbors({ q: 0, r: 0 }).map(hexKey)).size).toBe(6);
  });
  it('conversion lignes décalées ↔ axial est réversible', () => {
    for (let row = 0; row < 14; row++) for (let col = 0; col < 14; col++) {
      expect(toOffset(fromOffset(col, row))).toEqual({ col, row });
    }
  });
  it.each([[2, 10], [3, 12], [4, 14]] as const)('taille du plateau à %i joueurs : %i×%i', (n, size) => {
    expect(boardSize(n)).toEqual({ cols: size, rows: size });
  });
  it('inBounds respecte les limites', () => {
    const { cols, rows } = boardSize(2);
    expect(inBounds(fromOffset(0, 0), cols, rows)).toBe(true);
    expect(inBounds(fromOffset(9, 9), cols, rows)).toBe(true);
    expect(inBounds(fromOffset(10, 0), cols, rows)).toBe(false);
    expect(inBounds(fromOffset(0, 10), cols, rows)).toBe(false);
    expect(inBounds(fromOffset(-1, 3), cols, rows)).toBe(false);
  });
});

describe('départs', () => {
  it.each([2, 3, 4] as const)('%i joueurs : dans les limites, distincts, éloignés et sans contact', (n) => {
    const { cols, rows } = boardSize(n);
    const starts = startHexes(n);
    expect(starts.length).toBe(n);
    for (const s of starts) expect(inBounds(s, cols, rows)).toBe(true);
    for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) expect(hexDistance(starts[i], starts[j])).toBeGreaterThanOrEqual(5);
  });
});

describe('placement', () => {
  it('les spots sont libres, dans les limites et adjacents à une case existante', () => {
    const { cols, rows } = boardSize(2);
    const tiles = startHexes(2).map((hex) => ({ hex }));
    const spots = placementSpots(tiles, cols, rows);
    const taken = new Set(tiles.map((t) => hexKey(t.hex)));
    expect(spots.length).toBeGreaterThan(6);
    for (const s of spots) {
      expect(taken.has(hexKey(s))).toBe(false);
      expect(inBounds(s, cols, rows)).toBe(true);
      expect(neighbors(s).some((n) => taken.has(hexKey(n)))).toBe(true);
    }
    expect(new Set(spots.map(hexKey)).size).toBe(spots.length);
  });
  it('une case au coin n’a pas de spot hors limites', () => {
    const { cols, rows } = boardSize(2);
    const spots = placementSpots([{ hex: fromOffset(0, 0) }], cols, rows);
    for (const s of spots) expect(inBounds(s, cols, rows)).toBe(true);
  });
});

describe('piles', () => {
  it.each([2, 3, 4] as const)('%i joueurs : 3 piles de 4 cases par joueur, terrains à égalité', (n) => {
    const { piles } = buildPiles(7, n);
    expect(piles.length).toBe(3);
    for (const p of piles) expect(p.length).toBe(4 * n);
    const all = piles.flat();
    for (const t of ['forest', 'plain', 'hill', 'mountain'] as const) expect(all.filter((x) => x === t).length).toBe(3 * n);
  });
  it('est reproductible selon le seed et mélangé', () => {
    expect(buildPiles(1, 2).piles).toEqual(buildPiles(1, 2).piles);
    expect(buildPiles(1, 2).piles).not.toEqual(buildPiles(2, 2).piles);
  });
});
