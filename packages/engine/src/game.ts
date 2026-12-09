import { generateBoard, hexKey } from './board';
import { addBag, produceFor } from './economy';
import { PEOPLE_IDS } from './peoples';
import { nextRandom } from './rng';
import { updateExplored } from './vision';
import { MAX_ROUNDS, emptyBag } from './types';
import type { Difficulty, GameState, PeopleId, PlayerState } from './types';

export type PlayerSetup = { id: string; name: string; isAI: boolean };

export function newGame(opts: { seed: number; players: PlayerSetup[]; difficulty: Difficulty }): GameState {
  const n = opts.players.length as 2 | 3 | 4;
  if (n < 2 || n > 4) throw new Error('2 à 4 joueurs');
  const board = generateBoard(opts.seed, n);
  let rng = board.rng;
  const pool: PeopleId[] = [...PEOPLE_IDS];
  const players: PlayerState[] = opts.players.map((p) => {
    const [v, next] = nextRandom(rng);
    rng = next;
    const peopleId = pool.splice(Math.floor(v * pool.length), 1)[0];
    return {
      id: p.id, name: p.name, isAI: p.isAI, peopleId, declinedCount: 0,
      reserve: { ...emptyBag(), wood: 2, wheat: 2 }, vault: emptyBag(),
      troopsInReserve: 0, usedDeclineThisTurn: false, jumpUsed: false,
    };
  });
  const tiles = board.tiles;
  board.starts.forEach((hex, i) => {
    const t = tiles.find((x) => hexKey(x.hex) === hexKey(hex))!;
    t.owner = players[i].id;
    t.troops = 3;
  });
  const state: GameState = {
    rng, tiles, players, round: 1, maxRounds: MAX_ROUNDS, current: 0,
    difficulty: opts.difficulty, pendingTrade: null, finished: false, log: [], explored: {},
  };
  updateExplored(state);
  state.players[0].reserve = addBag(state.players[0].reserve, produceFor(state, players[0].id));
  return state;
}
