import type { PeopleId } from '@boardgame/shared';
import type { GameState, PlayerId, PlayerState } from './types';

export type PlayerView = Omit<PlayerState, 'deck' | 'hand'> & { handSize: number; deckSize: number; hand: string[] | null };
export type GameView = Omit<GameState, 'rng' | 'players' | 'draft'> & {
  players: PlayerView[];
  me: PlayerId;
  draft: { offers: PeopleId[]; taken: PeopleId[] } | null;
};

export function viewFor(state: GameState, me: PlayerId): GameView {
  const copy = structuredClone(state);
  const chooser = copy.players[copy.current]?.id;
  const players: PlayerView[] = copy.players.map(({ deck, hand, ...rest }) => ({
    ...rest, handSize: hand.length, deckSize: deck.length, hand: rest.id === me ? hand : null,
  }));
  const { rng: _rng, players: _p, draft, ...others } = copy;
  void _rng; void _p;
  return {
    ...others, players, me,
    draft: draft ? { offers: chooser === me ? draft.offers : [], taken: draft.taken } : null,
  };
}
