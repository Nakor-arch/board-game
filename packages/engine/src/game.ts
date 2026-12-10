import { boardSize, buildPiles, startHexes } from './board';
import { addBag, produceFor } from './economy';
import { PEOPLE_IDS } from './peoples';
import { drawOffers } from './draft';
import { nextRandom } from './rng';
import { MAX_ROUNDS, emptyBag } from './types';
import type { GameState, PeopleId, PlayerState, Tile } from './types';

export type PlayerSetup = { id: string; name: string; isAI: boolean };

export function newGame(opts: { seed: number; players: PlayerSetup[]; draft?: boolean }): GameState {
  const n = opts.players.length as 2 | 3 | 4;
  if (n < 2 || n > 4) throw new Error('2 à 4 joueurs');
  const { piles, rng: afterPiles } = buildPiles(opts.seed, n);
  let rng = afterPiles;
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
  const tiles: Tile[] = startHexes(n).map((hex, i) => ({ hex, terrain: 'plain', owner: players[i].id, troops: 3, declined: false }));
  const { cols, rows } = boardSize(n);
  const state: GameState = {
    rng, tiles, players, round: 1, maxRounds: MAX_ROUNDS, current: 0,
    phase: opts.draft ? 'draft' : 'terraform', draft: null, drawn: null, piles, cols, rows,
    pendingTrade: null, finished: false, log: [],
  };
  if (opts.draft) {
    const { offers, rng: next } = drawOffers(state.rng, []);
    state.rng = next;
    state.draft = { offers, taken: [] };
  } else {
    state.players[0].reserve = addBag(state.players[0].reserve, produceFor(state, players[0].id));
  }
  return state;
}
