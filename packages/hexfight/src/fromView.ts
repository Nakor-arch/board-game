import type { GameView } from './view';
import type { GameState, PlayerState } from './types';

/** Reconstruit un état pour valider la légalité d'actions : cartes cachées = '?', hasard neutre. */
export function stateFromView(view: GameView): GameState {
  const players: PlayerState[] = view.players.map(({ handSize, deckSize, hand, ...rest }) => ({
    ...rest, hand: hand ?? Array(handSize).fill('?'), deck: Array(deckSize).fill('?'),
  }));
  const { me: _me, players: _p, draft, ...others } = structuredClone(view);
  void _me; void _p;
  return { ...others, rng: 0, players, draft: draft ? { offers: draft.offers, taken: draft.taken } : null };
}
