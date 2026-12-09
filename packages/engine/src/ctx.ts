import { RESOURCES } from './types';
import type { Bag, GameState, PlayerId, PlayerState } from './types';
import { bagCovers } from './economy';

export const playerById = (s: GameState, id: PlayerId): PlayerState | undefined => s.players.find((p) => p.id === id);
export const currentPlayer = (s: GameState): PlayerState => s.players[s.current];

export const canAfford = (p: PlayerState, cost: Partial<Bag>): boolean => {
  const total = {} as Bag;
  for (const r of RESOURCES) total[r] = p.reserve[r] + p.vault[r];
  return bagCovers(total, cost);
};

/** Prélève d'abord la réserve visible, puis le coffre. Suppose canAfford. */
export const spend = (p: PlayerState, cost: Partial<Bag>): void => {
  for (const r of RESOURCES) {
    let need = cost[r] ?? 0;
    const fromReserve = Math.min(need, p.reserve[r]);
    p.reserve[r] -= fromReserve;
    need -= fromReserve;
    p.vault[r] -= need;
  }
};

export const gain = (p: PlayerState, bag: Partial<Bag>): void => {
  for (const r of RESOURCES) p.reserve[r] += bag[r] ?? 0;
};

export type Handler<A> = (s: GameState, a: A) => string | null;
