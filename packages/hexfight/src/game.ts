import { PEOPLE_IDS, drawOffers, nextRandom } from '@boardgame/shared';
import type { PeopleId } from '@boardgame/shared';
import { HERO_HP, START_HAND } from './config';
import { buildDeck } from './decks';
import { startTurn } from './turn';
import type { GameState, PlayerId, PlayerState } from './types';

export type NewGameOptions = {
  seed: number;
  players: { id: PlayerId; name: string; isAI: boolean; peopleId?: PeopleId }[];
  draft?: boolean;
};

function shuffle<T>(state: GameState, arr: T[]): void {
  for (let i = arr.length - 1; i > 0; i--) {
    const [v, next] = nextRandom(state.rng);
    state.rng = next;
    const j = Math.floor(v * (i + 1));
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
}

/** Mélange les decks, distribue les mains et lance le premier tour. */
export function beginPlay(state: GameState): void {
  for (const p of state.players) {
    p.deck = buildDeck(p.peopleId);
    shuffle(state, p.deck);
    p.hand = p.deck.splice(0, START_HAND);
  }
  state.current = 0;
  state.round = 1;
  startTurn(state);
}

export function newGame(opts: NewGameOptions): GameState {
  const n = opts.players.length;
  if (n < 2 || n > 4) throw new Error('HexFight se joue de 2 à 4 joueurs.');
  const players: PlayerState[] = opts.players.map((p, i) => ({
    id: p.id, name: p.name, isAI: p.isAI, peopleId: p.peopleId ?? PEOPLE_IDS[i],
    hp: HERO_HP, armor: 0, mana: 0, maxMana: 0, deck: [], hand: [], board: [], heroPowerUsed: false, alive: true,
  }));
  const state: GameState = {
    rng: opts.seed, players, current: 0, round: 1, phase: 'draft', draft: null, nextUid: 1, finished: false, winner: null, log: [],
  };
  if (opts.draft) {
    const first = drawOffers(state.rng, []);
    state.rng = first.rng;
    state.draft = { offers: first.offers, taken: [] };
  } else {
    beginPlay(state);
  }
  return state;
}
