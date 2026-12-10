import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/index';
import type { GameState, PeopleId, Target } from '../src/index';
import { mk, mkState } from './helpers';

function mkWith(people: PeopleId): GameState {
  const s = mkState(2);
  s.players[0].peopleId = people; s.players[0].mana = 5;
  return s;
}
const hp = (s: GameState, target?: Target, handIndex?: number) => applyAction(s, { type: 'heroPower', player: 'p0', target, handIndex });

describe('pouvoirs de héros', () => {
  it('orques : +1 attaque jusqu’à la fin du tour', () => {
    const s = mkWith('orques'); s.players[0].board = [mk(1)];
    let r = hp(s, { kind: 'minion', uid: 1 });
    expect(r.ok && r.state.players[0].board[0].bonusAttack).toBe(1);
    expect(r.ok && r.state.players[0].mana).toBe(3);
    expect(hp(s).ok).toBe(false);
    if (r.ok) {
      r = applyAction(applyAction(r.state, { type: 'nextStep', player: 'p0' }).ok ? (applyAction(r.state, { type: 'nextStep', player: 'p0' }) as any).state : r.state, { type: 'nextStep', player: 'p0' });
      expect(r.ok && r.state.players[0].board[0].bonusAttack).toBe(0);
    }
  });
  it('fermiers : soigne 2', () => {
    const s = mkWith('fermiers'); s.players[0].hp = 20;
    const r = hp(s, { kind: 'hero', player: 'p0' });
    expect(r.ok && r.state.players[0].hp).toBe(22);
  });
  it('nains : +2 armure', () => {
    const r = hp(mkWith('nains'));
    expect(r.ok && r.state.players[0].armor).toBe(2);
  });
  it('nomades : réveille un serviteur épuisé, refus sinon', () => {
    const s = mkWith('nomades'); s.players[0].board = [mk(1, 'soldat', { exhausted: true }), mk(2)];
    const r = hp(s, { kind: 'minion', uid: 1 });
    expect(r.ok && r.state.players[0].board[0].exhausted).toBe(false);
    expect(hp(s, { kind: 'minion', uid: 2 }).ok).toBe(false);
  });
  it('marchands : défausse puis pioche, refus sans carte valide', () => {
    const s = mkWith('marchands'); s.players[0].hand = ['recrue', 'soldat'];
    const r = hp(s, undefined, 0);
    expect(r.ok && r.state.players[0].hand).toHaveLength(2);
    expect(r.ok && r.state.players[0].hand).not.toContain('recrue');
    expect(hp(s).ok).toBe(false);
    expect(hp(s, undefined, 9).ok).toBe(false);
  });
  it('sylvains : invoque un rejeton, refus plateau plein', () => {
    const r = hp(mkWith('sylvains'));
    expect(r.ok && r.state.players[0].board[0].cardId).toBe('rejeton');
    const s = mkWith('sylvains'); s.players[0].board = [1, 2, 3, 4, 5].map((i) => mk(i));
    expect(hp(s).ok).toBe(false);
  });
  it('refus : mana insuffisant', () => {
    const s = mkWith('nains'); s.players[0].mana = 1;
    expect(hp(s).ok).toBe(false);
  });
});
