import { emptyBag } from './types';
import type { GameState } from './types';
import type { GameView } from './view';

/** Reconstitue un état jouable à partir d'une vue (coffres adverses vides, cases inconnues neutres, rng nul) pour tester la légalité. */
export function stateFromView(view: GameView): GameState {
  const { me: _me, tiles, players, ...rest } = structuredClone(view);
  void _me;
  const full = players.map((p) => ({ ...p, vault: p.vault ?? emptyBag() }));
  return {
    ...rest,
    players: full,
    tiles: tiles.map((t) => ({ hex: t.hex, terrain: t.terrain ?? 'plain', owner: t.owner, troops: t.troops, declined: t.declined })),
    rng: 0,
    explored: {},
    current: full.findIndex((p) => p.id === view.me),
  };
}
