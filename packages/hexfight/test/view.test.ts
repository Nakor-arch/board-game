import { describe, it, expect } from 'vitest';
import { newGame, stateFromView, viewFor } from '../src/index';
import { mkState } from './helpers';

describe('vues', () => {
  it('cache mains adverses, decks et hasard', () => {
    const s = mkState(3);
    const v = viewFor(s, 'p0');
    expect(v.players[0].hand).toEqual(s.players[0].hand);
    expect(v.players[1].hand).toBeNull();
    expect(v.players[1].handSize).toBe(s.players[1].hand.length);
    const json = JSON.stringify(v);
    expect(json).not.toContain('"deck"');
    expect(json).not.toContain('"rng"');
    expect(v.players[0].deckSize).toBe(s.players[0].deck.length);
  });
  it('les offres de draft ne sont visibles que du joueur qui choisit', () => {
    const s = newGame({ seed: 2, players: [{ id: 'a', name: 'A', isAI: false }, { id: 'b', name: 'B', isAI: true }], draft: true });
    expect(viewFor(s, 'a').draft!.offers).toHaveLength(3);
    expect(viewFor(s, 'b').draft!.offers).toHaveLength(0);
  });
  it('stateFromView garde les tailles et la vraie main de me', () => {
    const s = mkState(2);
    const r = stateFromView(viewFor(s, 'p0'));
    for (let i = 0; i < 2; i++) {
      expect(r.players[i].hand).toHaveLength(s.players[i].hand.length);
      expect(r.players[i].deck).toHaveLength(s.players[i].deck.length);
    }
    expect(r.players[0].hand).toEqual(s.players[0].hand);
    expect(r.players[1].hand.every((c) => c === '?')).toBe(true);
  });
});
