import { emptyBag } from './types';
import type { GameState } from './types';
import type { GameView } from './view';

/** Reconstitue un état jouable à partir d'une vue (coffres adverses vides, piles factices, rng nul) pour tester la légalité. */
export function stateFromView(view: GameView): GameState {
  const { me: _me, pileSizes, players, ...rest } = structuredClone(view);
  void _me;
  const full = players.map((p) => ({ ...p, vault: p.vault ?? emptyBag() }));
  return {
    ...rest,
    players: full,
    piles: pileSizes.map((n) => Array(n).fill('plain')),
    rng: 0,
    current: full.findIndex((p) => p.id === view.me),
  };
}
