import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import { answerTrade, chooseAction } from '../src/ai';
import { computeScores } from '../src/scoring';
import { viewFor } from '../src/view';
import { newGame } from '../src/game';
import { emptyBag } from '../src/types';
import type { GameState } from '../src/types';
import { mkGame, tileAt } from './helpers';

function simulate(players: number, seed: number) {
  let s: GameState = newGame({ seed, difficulty: 'normal', players: Array.from({ length: players }, (_, i) => ({ id: 'p' + i, name: 'P' + i, isAI: true })) });
  let actions = 0;
  while (!s.finished) {
    const id = s.players[s.current].id;
    for (let guard = 0; guard < 300; guard++) {
      const a = chooseAction(viewFor(s, id));
      const r = applyAction(s, a);
      if (!r.ok) throw new Error(`action refusée (${a.type}) : ${r.error}`);
      s = r.state; actions++;
      if (a.type === 'endTurn' || s.finished) break;
      if (guard === 299) throw new Error('tour interminable');
    }
  }
  return { s, actions };
}

describe('IA', () => {
  it.each([2, 3, 4])('joue une partie complète à %i joueurs sans action refusée', (n) => {
    const { s, actions } = simulate(n, 100 + n);
    expect(s.finished).toBe(true);
    expect(actions).toBeLessThan(2000);
  });
  it('est reproductible', () => {
    const rank = (x: GameState) => computeScores(x).map((c) => `${c.playerId}:${c.score}`).join();
    expect(rank(simulate(3, 5).s)).toBe(rank(simulate(3, 5).s));
  });
  it('les IA étendent leur territoire', () => {
    const { s } = simulate(2, 9);
    expect(s.tiles.filter((t) => t.owner).length).toBeGreaterThan(2);
  });
  it('answerTrade refuse une offre qu’elle ne peut pas payer', () => {
    const s = mkGame(2);
    for (const t of s.tiles) { t.owner = null; t.troops = 0; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 1, 0).owner = 'p1';
    s.players[1].reserve = emptyBag();
    s.pendingTrade = { from: 'p0', to: 'p1', give: { wood: 1 }, get: { wheat: 1 } };
    expect(answerTrade(viewFor(s, 'p1'))).toMatchObject({ type: 'respondTrade', accept: false });
  });
  it('answerTrade accepte une offre avantageuse', () => {
    const s = mkGame(2);
    for (const t of s.tiles) { t.owner = null; t.troops = 0; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 1, 0).owner = 'p1';
    s.players[0].reserve = { ...emptyBag(), wood: 3 }; s.players[1].reserve = { ...emptyBag(), wheat: 2 };
    s.pendingTrade = { from: 'p0', to: 'p1', give: { wood: 2 }, get: { wheat: 1 } };
    expect(answerTrade(viewFor(s, 'p1'))).toMatchObject({ type: 'respondTrade', accept: true });
  });
});

describe('IA et coffre du proposant (revue finale)', () => {
  it('accepte une offre payée par le coffre du proposant', () => {
    const s = mkGame(2);
    for (const t of s.tiles) { t.owner = null; t.troops = 0; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 1, 0).owner = 'p1';
    s.players[0].reserve = emptyBag(); s.players[0].vault = { ...emptyBag(), wood: 2 };
    s.players[1].reserve = { ...emptyBag(), wheat: 2 };
    s.pendingTrade = { from: 'p0', to: 'p1', give: { wood: 2 }, get: { wheat: 1 } };
    expect(answerTrade(viewFor(s, 'p1'))).toMatchObject({ type: 'respondTrade', accept: true });
  });
});
