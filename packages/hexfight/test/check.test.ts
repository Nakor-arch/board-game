import { describe, it, expect } from 'vitest';
import { attackTargets, checkAction, viewFor } from '../src/index';
import { mk, mkState } from './helpers';

describe('checkAction / attackTargets', () => {
  it('null si légale, message sinon, vue intacte', () => {
    const s = mkState(2);
    const v = viewFor(s, 'p0');
    const before = JSON.stringify(v);
    expect(checkAction(v, { type: 'nextStep', player: 'p0' })).toBeNull();
    expect(checkAction(v, { type: 'nextStep', player: 'p1' })).toMatch(/tour/);
    expect(checkAction(v, { type: 'playCard', player: 'p0', handIndex: 42 })).not.toBeNull();
    expect(JSON.stringify(v)).toBe(before);
  });
  it('cartes de ma main : jouables vérifiées sur la vue', () => {
    const s = mkState(2); s.players[0].hand = ['recrue']; s.players[0].mana = 3;
    expect(checkAction(viewFor(s, 'p0'), { type: 'playCard', player: 'p0', handIndex: 0 })).toBeNull();
  });
  it('attackTargets respecte la Provocation et exclut mes unités', () => {
    const s = mkState(3); s.phase = 'combat';
    s.players[0].board = [mk(1)];
    s.players[1].board = [mk(2, 'sentinelle'), mk(3)];
    s.players[2].board = [mk(4)];
    const t = attackTargets(viewFor(s, 'p0'), 1);
    expect(t).toContainEqual({ kind: 'minion', uid: 2 });
    expect(t).not.toContainEqual({ kind: 'minion', uid: 3 });
    expect(t).not.toContainEqual({ kind: 'hero', player: 'p1' });
    expect(t).toContainEqual({ kind: 'hero', player: 'p2' });
    expect(t).not.toContainEqual({ kind: 'minion', uid: 1 });
  });
});
