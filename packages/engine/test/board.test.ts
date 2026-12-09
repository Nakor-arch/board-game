import { describe, it, expect } from 'vitest';
import { generateBoard, neighbors, hexKey } from '../src/board';

const dist = (a: { q: number; r: number }, b: { q: number; r: number }) =>
  (Math.abs(a.q - b.q) + Math.abs(a.q + a.r - b.q - b.r) + Math.abs(a.r - b.r)) / 2;

describe('board', () => {
  it('a 61 cases', () => {
    expect(generateBoard(1, 2).tiles.length).toBe(61);
  });
  it('est reproductible selon le seed', () => {
    const t = (s: number) => generateBoard(s, 2).tiles.map((x) => x.terrain).join();
    expect(t(1)).toBe(t(1));
    expect(t(1)).not.toBe(t(2));
  });
  it('neighbors donne 6 voisins distincts', () => {
    const n = neighbors({ q: 0, r: 0 });
    expect(new Set(n.map(hexKey)).size).toBe(6);
  });
  it.each([2, 3, 4] as const)('départs pour %i joueurs', (n) => {
    const b = generateBoard(3, n);
    expect(b.starts.length).toBe(n);
    const min = n === 4 ? 3 : 4;
    for (const s of b.starts) {
      expect(b.tiles.find((t) => hexKey(t.hex) === hexKey(s))?.terrain).toBe('plain');
    }
    for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) expect(dist(b.starts[i], b.starts[j])).toBeGreaterThanOrEqual(min);
  });
});
