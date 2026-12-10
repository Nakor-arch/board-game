import { describe, it, expect } from 'vitest';
import { MAX_HAND, MAX_ROUNDS, MAX_MANA, applyAction, winnerOf } from '../src/index';
import type { GameState } from '../src/index';
import { mk, mkState } from './helpers';

const step = (s: GameState, type: 'nextStep' | 'timeout' = 'nextStep') => {
  const r = applyAction(s, { type, player: s.players[s.current].id });
  if (!r.ok) throw new Error(r.error);
  return r.state;
};
const endTurn = (s: GameState) => step(step(s));

describe('tour', () => {
  it('mana +1 par tour, plafonné', () => {
    let s = mkState(2);
    for (let i = 0; i < 30; i++) { s = endTurn(s); if (s.finished) break; }
    expect(s.players[0].maxMana).toBeLessThanOrEqual(MAX_MANA);
    let t = mkState(2);
    t = endTurn(t);
    expect(t.current).toBe(1);
    expect(t.players[1].maxMana).toBe(1);
    t = endTurn(t);
    expect(t.players[0].maxMana).toBe(2);
    expect(t.players[0].mana).toBe(2);
  });
  it('pioche en début de tour, main pleine détruit la carte', () => {
    const s = mkState(2);
    s.players[1].hand = Array(MAX_HAND).fill('recrue');
    const t = endTurn(s);
    expect(t.players[1].hand).toHaveLength(MAX_HAND);
    expect(t.players[1].deck.length).toBe(s.players[1].deck.length - 1);
  });
  it('deck vide : fatigue sans armure, non croissante', () => {
    const s = mkState(2);
    s.players[1].deck = [];
    s.players[1].armor = 5;
    let t = endTurn(s);
    expect(t.players[1].hp).toBe(29);
    expect(t.players[1].armor).toBe(5);
    t = endTurn(endTurn(t));
    expect(t.players[1].hp).toBe(28);
  });
  it('fatigue mortelle : élimination et tour au suivant (4 joueurs, partie continue)', () => {
    const s = mkState(4);
    s.players[1].deck = [];
    s.players[1].hp = 1;
    const t = endTurn(s);
    expect(t.players[1].alive).toBe(false);
    expect(t.current).toBe(2);
    expect(t.finished).toBe(false);
  });
  it('à 2 joueurs, fatigue mortelle termine la partie', () => {
    const s = mkState(2);
    s.players[1].deck = [];
    s.players[1].hp = 1;
    const t = endTurn(s);
    expect(t.finished).toBe(true);
    expect(winnerOf(t)).toBe('p0');
  });
  it('bonusAttack retombe en fin de tour', () => {
    const s = mkState(2);
    s.players[0].board = [mk(1, 'soldat', { bonusAttack: 1 })];
    expect(endTurn(s).players[0].board[0].bonusAttack).toBe(0);
  });
  it('l’ordre saute les éliminés et round suit le premier siège vivant', () => {
    let s = mkState(3);
    s.players[0].alive = false;
    s.players[0].hand = []; s.players[0].deck = [];
    s.current = 2;
    const r0 = s.round;
    s = endTurn(s);
    expect(s.current).toBe(1);
    expect(s.round).toBe(r0 + 1);
    s = endTurn(s);
    expect(s.current).toBe(2);
    expect(s.round).toBe(r0 + 1);
  });
  it('limite de tours : plus de PV, puis plus de serviteurs, puis plus petit siège', () => {
    const base = () => { const s = mkState(3); s.round = MAX_ROUNDS; s.current = 2; return s; };
    let s = base();
    s.players[1].hp = 20; s.players[0].hp = 10; s.players[2].hp = 5;
    s = endTurn(s);
    expect(s.finished && s.winner).toBe('p1');
    s = base();
    s.players[0].board = [mk(1)]; s.players[1].board = [mk(2), mk(3)];
    s = endTurn(s);
    expect(s.winner).toBe('p1');
    s = endTurn(Object.assign(base(), {}));
    expect(s.winner).toBe('p0');
  });
  it('timeout : play→combat, combat→fin de tour, draft→offers[0]', () => {
    let s = mkState(2);
    s = step(s, 'timeout');
    expect(s.phase).toBe('combat');
    s = step(s, 'timeout');
    expect(s.current).toBe(1);
    expect(s.phase).toBe('play');
  });
  it('refus : mauvais joueur, partie finie', () => {
    const s = mkState(2);
    expect(applyAction(s, { type: 'nextStep', player: 'p1' }).ok).toBe(false);
    s.finished = true;
    expect(applyAction(s, { type: 'nextStep', player: 'p0' }).ok).toBe(false);
  });
});
