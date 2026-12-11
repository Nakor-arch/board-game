import { describe, it, expect } from 'vitest';
import { analyzeCard, analyzeHeroPower, attackOptions, isMyTurn, readyAttackers } from '../src/presentation/interaction';
import { mk, mkState, v } from './presentationHelpers';

describe('interaction', () => {
  it('carte sans cible : direct', () => {
    const s = mkState(); s.players[0].hand = ['soldat']; s.players[0].mana = 5;
    expect(analyzeCard(v(s), 0)).toEqual({ kind: 'direct' });
  });
  it('éclair : cibles adverses uniquement', () => {
    const s = mkState(3); s.players[0].hand = ['eclair']; s.players[0].mana = 5;
    s.players[0].board = [mk(1)]; s.players[1].board = [mk(2)];
    const a = analyzeCard(v(s), 0);
    expect(a.kind).toBe('target');
    if (a.kind === 'target') {
      expect(a.targets).toContainEqual({ kind: 'hero', player: 'ai0' });
      expect(a.targets).toContainEqual({ kind: 'minion', uid: 2 });
      expect(a.targets).not.toContainEqual({ kind: 'hero', player: 'human' });
      expect(a.targets).not.toContainEqual({ kind: 'minion', uid: 1 });
    }
  });
  it('renfort sans serviteur allié, ou trop cher : bloqué avec raison', () => {
    const s = mkState(); s.players[0].hand = ['renfort', 'geant']; s.players[0].mana = 3;
    for (const i of [0, 1]) {
      const a = analyzeCard(v(s), i);
      expect(a.kind).toBe('blocked');
      if (a.kind === 'blocked') expect(a.reason.length).toBeGreaterThan(0);
    }
  });
  it('cri de guerre ciblé sans cible allié valide : direct', () => {
    const s = mkState(); s.players[0].hand = ['fermier-geant']; s.players[0].mana = 6;
    expect(analyzeCard(v(s), 0).kind).not.toBe('blocked');
  });
  it('pouvoirs : marchands = discard, nains = direct, mana insuffisant = bloqué', () => {
    let s = mkState(2, ['marchands', 'orques']); s.players[0].mana = 3; s.players[0].hand = ['recrue', 'soldat'];
    const a = analyzeHeroPower(v(s));
    expect(a.kind).toBe('discard');
    if (a.kind === 'discard') expect(a.indexes).toEqual([0, 1]);
    s = mkState(2, ['nains', 'orques']); s.players[0].mana = 3;
    expect(analyzeHeroPower(v(s))).toEqual({ kind: 'direct' });
    s.players[0].mana = 1;
    expect(analyzeHeroPower(v(s)).kind).toBe('blocked');
  });
  it('orques : ciblage de mes serviteurs', () => {
    const s = mkState(2, ['orques', 'nains']); s.players[0].mana = 3; s.players[0].board = [mk(1)];
    const a = analyzeHeroPower(v(s));
    expect(a).toEqual({ kind: 'target', targets: [{ kind: 'minion', uid: 1 }] });
  });
  it('attaquants prêts et cibles', () => {
    const s = mkState(2);
    s.players[0].board = [mk(1), mk(2, 'soldat', { exhausted: true })];
    s.players[1].board = [mk(3, 'sentinelle'), mk(4)];
    expect(readyAttackers(v(s))).toEqual([]);
    s.phase = 'combat';
    expect(readyAttackers(v(s))).toEqual([1]);
    expect(attackOptions(v(s), 1)).toEqual([{ kind: 'minion', uid: 3 }]);
  });
  it('isMyTurn', () => {
    const s = mkState();
    expect(isMyTurn(v(s))).toBe(true);
    s.current = 1;
    expect(isMyTurn(v(s))).toBe(false);
    const d = { ...v(mkState()), phase: 'draft' as const };
    expect(isMyTurn(d)).toBe(false);
  });
});
