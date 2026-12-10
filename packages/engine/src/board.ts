import { nextRandom } from './rng';
import type { Hex, Terrain } from './types';

const DIRS: Hex[] = [
  { q: 1, r: 0 }, { q: 1, r: -1 }, { q: 0, r: -1 },
  { q: -1, r: 0 }, { q: -1, r: 1 }, { q: 0, r: 1 },
];
const TERRAINS: Terrain[] = ['forest', 'plain', 'hill', 'mountain'];

export const hexKey = (h: Hex): string => `${h.q},${h.r}`;
export const neighbors = (h: Hex): Hex[] => DIRS.map((d) => ({ q: h.q + d.q, r: h.r + d.r }));
export const hexDistance = (a: Hex, b: Hex): number =>
  (Math.abs(a.q - b.q) + Math.abs(a.q + a.r - b.q - b.r) + Math.abs(a.r - b.r)) / 2;

/** Grille en lignes décalées : colonne/ligne ↔ coordonnées axiales. */
export const toOffset = (h: Hex): { col: number; row: number } => ({ col: h.q + (h.r - (h.r & 1)) / 2, row: h.r });
export const fromOffset = (col: number, row: number): Hex => ({ q: col - (row - (row & 1)) / 2, r: row });

export const boardSize = (playerCount: 2 | 3 | 4): { cols: number; rows: number } => {
  const size = playerCount === 2 ? 10 : playerCount === 3 ? 12 : 14;
  return { cols: size, rows: size };
};

export function inBounds(h: Hex, cols: number, rows: number): boolean {
  const { col, row } = toOffset(h);
  return col >= 0 && col < cols && row >= 0 && row < rows;
}

/** Cases de départ : éloignées les unes des autres, sans contact. */
export function startHexes(playerCount: 2 | 3 | 4): Hex[] {
  const spots: Record<2 | 3 | 4, [number, number][]> = {
    2: [[2, 2], [7, 7]],
    3: [[2, 2], [9, 2], [5, 9]],
    4: [[2, 2], [11, 2], [2, 11], [11, 11]],
  };
  return spots[playerCount].map(([c, r]) => fromOffset(c, r));
}

/** Emplacements libres, dans les limites, adjacents à une case existante. */
export function placementSpots(tiles: { hex: Hex }[], cols: number, rows: number): Hex[] {
  const taken = new Set(tiles.map((t) => hexKey(t.hex)));
  const seen = new Set<string>();
  const out: Hex[] = [];
  for (const t of tiles) {
    for (const n of neighbors(t.hex)) {
      const k = hexKey(n);
      if (taken.has(k) || seen.has(k) || !inBounds(n, cols, rows)) continue;
      seen.add(k);
      out.push(n);
    }
  }
  return out;
}

/** 3 piles de 4 cases par joueur : terrains à égalité, mélangés puis distribués. */
export function buildPiles(seed: number, playerCount: 2 | 3 | 4): { piles: Terrain[][]; rng: number } {
  const per = 4 * playerCount;
  const deck: Terrain[] = TERRAINS.flatMap((t) => Array<Terrain>(3 * playerCount).fill(t));
  let rng = seed;
  for (let i = deck.length - 1; i > 0; i--) {
    const [v, next] = nextRandom(rng);
    rng = next;
    const j = Math.floor(v * (i + 1));
    [deck[i], deck[j]] = [deck[j], deck[i]];
  }
  return { piles: [deck.slice(0, per), deck.slice(per, 2 * per), deck.slice(2 * per)], rng };
}
