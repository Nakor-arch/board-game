import { newGame } from '../src/game';
import { hexKey } from '../src/board';
import type { GameState, Hex, PeopleId, Phase, PlayerState, Terrain, Tile } from '../src/types';

const TERRAINS: Terrain[] = ['forest', 'plain', 'hill', 'mountain'];
const CORNERS: Hex[] = [{ q: 4, r: 0 }, { q: 0, r: 4 }, { q: -4, r: 4 }, { q: -4, r: 0 }, { q: 0, r: -4 }, { q: 4, r: -4 }];
const START_IDX: Record<number, number[]> = { 2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4] };

/** Partie de test : plateau complet de rayon 4 (61 cases neutres) pour poser librement des cases, étape de conquête par défaut. */
export function mkGame(n = 2, seed = 1, phase: Phase = 'conquest'): GameState {
  const players = Array.from({ length: n }, (_, i) => ({ id: 'p' + i, name: 'P' + i, isAI: false }));
  const s = newGame({ seed, players });
  const starts = new Map(START_IDX[n].map((c, i) => [hexKey(CORNERS[c]), s.players[i].id]));
  const tiles: Tile[] = [];
  for (let q = -4; q <= 4; q++) {
    for (let r = Math.max(-4, -q - 4); r <= Math.min(4, -q + 4); r++) {
      const owner = starts.get(`${q},${r}`) ?? null;
      tiles.push({ hex: { q, r }, terrain: owner ? 'plain' : TERRAINS[(q * 3 + r * 5 + 40) % 4], owner, troops: owner ? 3 : 0, declined: false });
    }
  }
  s.tiles = tiles;
  s.cols = s.rows = 100;
  s.phase = phase;
  s.players[0].reserve = { wood: 2, wheat: 2, stone: 0, iron: 0 };
  return s;
}
export const setPeople = (s: GameState, i: number, p: PeopleId) => { s.players[i].peopleId = p; };
export const tileAt = (s: GameState, q: number, r: number): Tile => s.tiles.find((t) => hexKey(t.hex) === `${q},${r}`)!;
export const me = (s: GameState): PlayerState => s.players[s.current];
