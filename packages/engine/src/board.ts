import { nextRandom } from './rng';
import type { Hex, Terrain, Tile } from './types';

const R = 4;
const DIRS: Hex[] = [
  { q: 1, r: 0 }, { q: 1, r: -1 }, { q: 0, r: -1 },
  { q: -1, r: 0 }, { q: -1, r: 1 }, { q: 0, r: 1 },
];
const CORNERS: Hex[] = [
  { q: R, r: 0 }, { q: 0, r: R }, { q: -R, r: R },
  { q: -R, r: 0 }, { q: 0, r: -R }, { q: R, r: -R },
];
const START_CORNERS: Record<2 | 3 | 4, number[]> = { 2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4] };
const TERRAINS: Terrain[] = ['forest', 'plain', 'hill', 'mountain'];

export const hexKey = (h: Hex): string => `${h.q},${h.r}`;
export const neighbors = (h: Hex): Hex[] => DIRS.map((d) => ({ q: h.q + d.q, r: h.r + d.r }));
export const hexDistance = (a: Hex, b: Hex): number =>
  (Math.abs(a.q - b.q) + Math.abs(a.q + a.r - b.q - b.r) + Math.abs(a.r - b.r)) / 2;

export function generateBoard(seed: number, playerCount: 2 | 3 | 4): { tiles: Tile[]; starts: Hex[]; rng: number } {
  let rng = seed;
  const starts = START_CORNERS[playerCount].map((i) => CORNERS[i]);
  const startKeys = new Set(starts.map(hexKey));
  const tiles: Tile[] = [];
  for (let q = -R; q <= R; q++) {
    for (let r = Math.max(-R, -q - R); r <= Math.min(R, -q + R); r++) {
      const hex = { q, r };
      let terrain: Terrain = 'plain';
      if (!startKeys.has(hexKey(hex))) {
        const [v, next] = nextRandom(rng);
        rng = next;
        terrain = TERRAINS[Math.floor(v * 4)];
      }
      tiles.push({ hex, terrain, owner: null, troops: 0, declined: false });
    }
  }
  return { tiles, starts, rng };
}
