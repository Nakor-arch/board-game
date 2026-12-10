import { CARDS, newGame, viewFor } from '@boardgame/hexfight';
import type { GameState, Minion, PeopleId } from '@boardgame/hexfight';

export function mkState(n = 2, people?: PeopleId[]): GameState {
  const players = Array.from({ length: n }, (_, i) => ({ id: i === 0 ? 'human' : `ai${i - 1}`, name: i === 0 ? 'Moi' : `IA ${i}`, isAI: i > 0, peopleId: people?.[i] }));
  return newGame({ seed: 1, players });
}
export function mk(uid: number, cardId = 'soldat', o: Partial<Minion> = {}): Minion {
  const c = CARDS[cardId];
  return { uid, cardId, attack: c.attack!, health: c.health!, maxHealth: c.health!, keywords: [...(c.keywords ?? [])], exhausted: false, attacked: false, bonusAttack: 0, ...o };
}
export const v = (s: GameState) => viewFor(s, 'human');

import { vi } from 'vitest';
/** Laisse se terminer la lecture des actions (pauses et animations) avec des minuteries factices. */
export function drain(root: HTMLElement): void {
  for (let i = 0; i < 3000; i++) {
    if (root.querySelector('.hf-game') && !root.querySelector('.hf-game.locked')) return;
    vi.advanceTimersByTime(100);
  }
}
