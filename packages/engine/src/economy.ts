import { PEOPLES } from './peoples';
import { RESOURCES, TERRAIN_RESOURCE, emptyBag } from './types';
import type { Bag, GameState, PlayerId } from './types';

export const addBag = (a: Bag, b: Partial<Bag>): Bag => {
  const out = { ...a };
  for (const r of RESOURCES) out[r] += b[r] ?? 0;
  return out;
};
export const bagTotal = (b: Partial<Bag>): number => RESOURCES.reduce((n, r) => n + (b[r] ?? 0), 0);
export const bagCovers = (have: Bag, need: Partial<Bag>): boolean => RESOURCES.every((r) => have[r] >= (need[r] ?? 0));

export function produceFor(state: GameState, playerId: PlayerId): Bag {
  const player = state.players.find((p) => p.id === playerId);
  if (!player) return emptyBag();
  const people = PEOPLES[player.peopleId];
  const active = emptyBag();
  const declined = emptyBag();
  for (const t of state.tiles) {
    if (t.owner !== playerId) continue;
    const res = TERRAIN_RESOURCE[t.terrain];
    if (t.declined) declined[res] += 1;
    else active[res] += people.produce[t.terrain] ?? 1;
  }
  for (const r of RESOURCES) active[r] += Math.floor(declined[r] / 2);
  return active;
}
