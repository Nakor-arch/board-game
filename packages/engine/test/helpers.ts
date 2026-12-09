import { newGame } from '../src/game';
import type { GameState, PeopleId, PlayerState, Tile } from '../src/types';
import { hexKey } from '../src/board';

export function mkGame(n = 2, seed = 1): GameState {
  const players = Array.from({ length: n }, (_, i) => ({ id: 'p' + i, name: 'P' + i, isAI: false }));
  return newGame({ seed, players, difficulty: 'normal' });
}
export const setPeople = (s: GameState, i: number, p: PeopleId) => { s.players[i].peopleId = p; };
export const tileAt = (s: GameState, q: number, r: number): Tile =>
  s.tiles.find((t) => hexKey(t.hex) === `${q},${r}`)!;
export const me = (s: GameState): PlayerState => s.players[s.current];
