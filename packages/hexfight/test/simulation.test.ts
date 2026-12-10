import { describe, it, expect } from 'vitest';
import { MAX_BOARD, MAX_HAND, applyAction, chooseAction, newGame, viewFor } from '../src/index';
import type { GameState } from '../src/index';

function play(n: number, seed: number, draft: boolean): GameState {
  const players = Array.from({ length: n }, (_, i) => ({ id: `p${i}`, name: `P${i}`, isAI: true }));
  let s = newGame({ seed, players, draft });
  let guard = 0;
  while (!s.finished) {
    if (++guard > 20000) throw new Error(`partie sans fin (n=${n}, seed=${seed})`);
    const id = s.players[s.current].id;
    const r = applyAction(s, chooseAction(viewFor(s, id)));
    if (!r.ok) throw new Error(`action refusée : ${r.error} (n=${n}, seed=${seed})`);
    s = r.state;
    for (const p of s.players) {
      expect(p.hand.length).toBeLessThanOrEqual(MAX_HAND);
      expect(p.board.length).toBeLessThanOrEqual(MAX_BOARD);
    }
  }
  return s;
}

describe('parties complètes entre IA', () => {
  for (const n of [2, 3, 4]) {
    it(`${n} joueurs : 8 parties se terminent proprement`, () => {
      for (let seed = 1; seed <= 8; seed++) {
        const s = play(n, seed, seed % 2 === 0);
        expect(s.players.some((p) => p.id === s.winner)).toBe(true);
        expect(s.players.find((p) => p.id === s.winner)!.hp).toBeGreaterThan(0);
        expect(s.players.filter((p) => p.alive).every((p) => p.hp > 0)).toBe(true);
      }
    });
  }
  it('même graine, même journal', () => {
    expect(play(4, 11, true).log).toEqual(play(4, 11, true).log);
  });
});
