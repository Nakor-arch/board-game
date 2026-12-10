import { describe, it, expect } from 'vitest';
import { applyAction, chooseAction, checkAction, newGame, viewFor } from '../src/index';
import { mk, mkState } from './helpers';

describe('IA', () => {
  it('draft : choisit la première offre', () => {
    const s = newGame({ seed: 4, players: [{ id: 'a', name: 'A', isAI: true }, { id: 'b', name: 'B', isAI: true }], draft: true });
    const a = chooseAction(viewFor(s, 'a'));
    expect(a).toEqual({ type: 'choosePeople', player: 'a', peopleId: s.draft!.offers[0] });
  });
  it('joue une carte jouable, sinon passe', () => {
    const s = mkState(2); s.players[0].hand = ['recrue']; s.players[0].mana = 3;
    expect(chooseAction(viewFor(s, 'p0')).type).toBe('playCard');
    s.players[0].mana = 0; s.players[0].peopleId = 'nains';
    expect(chooseAction(viewFor(s, 'p0')).type).toBe('nextStep');
  });
  it('en combat, attaque la provocation', () => {
    const s = mkState(2); s.phase = 'combat';
    s.players[0].board = [mk(1, 'colosse')]; s.players[1].board = [mk(2, 'sentinelle'), mk(3, 'recrue')];
    expect(chooseAction(viewFor(s, 'p0'))).toMatchObject({ type: 'attack', target: { kind: 'minion', uid: 2 } });
  });
  it('toute action renvoyée est légale', () => {
    let s = mkState(3, 9);
    for (let i = 0; i < 300 && !s.finished; i++) {
      const id = s.players[s.current].id;
      const v = viewFor(s, id);
      const a = chooseAction(v);
      expect(checkAction(v, a)).toBeNull();
      const r = applyAction(s, a);
      if (!r.ok) throw new Error(r.error);
      s = r.state;
    }
  });
});
