import { hexDistance, hexKey } from './board';
import { PEOPLES } from './peoples';
import type { GameState, PlayerId } from './types';

/** Cases que le joueur voit en ce moment : les siennes et celles qu'il touche (2 cases pour les Nomades). */
export function visibleKeys(state: GameState, playerId: PlayerId): Set<string> {
  const player = state.players.find((p) => p.id === playerId);
  const out = new Set<string>();
  if (!player) return out;
  const radius = PEOPLES[player.peopleId].jumpExpansion ? 2 : 1;
  const mine = state.tiles.filter((t) => t.owner === playerId);
  for (const t of state.tiles) {
    if (mine.some((m) => hexDistance(m.hex, t.hex) <= radius)) out.add(hexKey(t.hex));
  }
  return out;
}

export function updateExplored(state: GameState): void {
  for (const p of state.players) {
    const seen = new Set(state.explored[p.id] ?? []);
    for (const k of visibleKeys(state, p.id)) seen.add(k);
    state.explored[p.id] = [...seen];
  }
}
