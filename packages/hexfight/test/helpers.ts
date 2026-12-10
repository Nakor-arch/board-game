import { CARDS, newGame } from '../src/index';
import type { GameState, Minion } from '../src/index';

export function mkState(n = 2, seed = 1): GameState {
  const players = Array.from({ length: n }, (_, i) => ({ id: `p${i}`, name: `P${i}`, isAI: false }));
  return newGame({ seed, players });
}

export function mk(uid: number, cardId = 'soldat', o: Partial<Minion> = {}): Minion {
  const c = CARDS[cardId];
  return { uid, cardId, attack: c.attack!, health: c.health!, maxHealth: c.health!, keywords: [...(c.keywords ?? [])], exhausted: false, attacked: false, bonusAttack: 0, ...o };
}
