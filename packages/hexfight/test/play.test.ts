import { describe, it, expect } from 'vitest';
import { MAX_BOARD, MAX_HAND, applyAction } from '../src/index';
import type { Action, GameState } from '../src/index';
import { mk, mkState } from './helpers';

function setup(hand: string[], mana = 10): GameState {
  const s = mkState(3);
  s.players[0].hand = hand; s.players[0].mana = mana;
  return s;
}
const play = (s: GameState, handIndex: number, target?: Action extends never ? never : any) =>
  applyAction(s, { type: 'playCard', player: 'p0', handIndex, target });

describe('jouer une carte', () => {
  it('serviteur : épuisé sauf charge, mana payé', () => {
    let r = play(setup(['soldat']), 0);
    expect(r.ok && r.state.players[0].board[0].exhausted).toBe(true);
    expect(r.ok && r.state.players[0].mana).toBe(7);
    r = play(setup(['cavalier']), 0);
    expect(r.ok && r.state.players[0].board[0].exhausted).toBe(false);
  });
  it('refus : mana, plateau plein, index, hors tour', () => {
    expect(play(setup(['soldat'], 2), 0).ok).toBe(false);
    const full = setup(['soldat']);
    full.players[0].board = Array.from({ length: MAX_BOARD }, (_, i) => mk(i + 1));
    expect(play(full, 0).ok).toBe(false);
    expect(play(setup(['soldat']), 5).ok).toBe(false);
    expect(applyAction(setup(['soldat']), { type: 'playCard', player: 'p1', handIndex: 0 }).ok).toBe(false);
    const combat = setup(['soldat']); combat.phase = 'combat';
    expect(play(combat, 0).ok).toBe(false);
  });
  it('cri de guerre ciblé : cible exigée, alliée refusée', () => {
    const s = setup(['seigneur-orque']);
    expect(play(s, 0).ok).toBe(false);
    expect(play(s, 0, { kind: 'hero', player: 'p0' }).ok).toBe(false);
    const r = play(s, 0, { kind: 'hero', player: 'p1' });
    expect(r.ok && r.state.players[1].hp).toBe(28);
  });
  it('cri de guerre sans cible valide est ignoré', () => {
    const r = applyAction(setup(['soldat']), { type: 'playCard', player: 'p0', handIndex: 0 });
    expect(r.ok).toBe(true);
  });
  it('sort buff sans serviteur allié refusé, avec cible accepté', () => {
    expect(play(setup(['renfort']), 0, { kind: 'minion', uid: 99 }).ok).toBe(false);
    const s = setup(['renfort']); s.players[0].board = [mk(1)];
    const r = play(s, 0, { kind: 'minion', uid: 1 });
    expect(r.ok && r.state.players[0].board[0].attack).toBe(5);
    expect(r.ok && r.state.players[0].board[0].maxHealth).toBe(5);
  });
  it('soin plafonné', () => {
    const s = setup(['bandage']); s.players[0].hp = 29;
    const r = play(s, 0, { kind: 'hero', player: 'p0' });
    expect(r.ok && r.state.players[0].hp).toBe(30);
  });
  it('éboulement touche tous les adversaires mais pas les alliés', () => {
    const s = setup(['eboulement']);
    s.players[0].board = [mk(1, 'colosse')];
    s.players[1].board = [mk(2, 'recrue'), mk(3, 'colosse')];
    s.players[2].board = [mk(4, 'recrue')];
    const r = play(s, 0);
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.state.players[0].board[0].health).toBe(7);
      expect(r.state.players[1].board.map((m) => m.uid)).toEqual([3]);
      expect(r.state.players[2].board).toHaveLength(0);
    }
  });
  it('invocation tronquée au plateau', () => {
    const s = setup(['floraison']);
    s.players[0].board = Array.from({ length: MAX_BOARD - 1 }, (_, i) => mk(i + 1));
    const r = play(s, 0);
    expect(r.ok && r.state.players[0].board).toHaveLength(MAX_BOARD);
  });
  it('pioche avec deck vide : fatigue', () => {
    const s = setup(['inspiration']); s.players[0].deck = [];
    const r = play(s, 0);
    expect(r.ok && r.state.players[0].hp).toBe(28);
  });
  it('pioche : main pleine détruit', () => {
    const s = setup(['inspiration', ...Array(MAX_HAND - 1).fill('recrue')]);
    const r = play(s, 0);
    expect(r.ok && r.state.players[0].hand).toHaveLength(MAX_HAND);
  });
  it('n’altère pas l’état d’entrée', () => {
    const s = setup(['soldat']);
    const before = structuredClone(s);
    play(s, 0);
    expect(s).toEqual(before);
  });
});
