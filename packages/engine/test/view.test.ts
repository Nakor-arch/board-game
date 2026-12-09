import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import { viewFor } from '../src/view';
import { emptyBag } from '../src/types';
import { mkGame } from './helpers';

describe('vues par joueur', () => {
  it('cache le coffre des adversaires, expose le sien', () => {
    const s = mkGame(3);
    s.players[1].vault = { ...emptyBag(), iron: 5 };
    const v = viewFor(s, 'p0');
    expect(v.players.find((p) => p.id === 'p1')!.vault).toBeUndefined();
    expect('vault' in v.players.find((p) => p.id === 'p1')!).toBe(false);
    expect(v.players.find((p) => p.id === 'p0')!.vault).toEqual(s.players[0].vault);
    expect(JSON.stringify(v)).not.toContain('"iron":5');
  });
  it('retire le rng', () => {
    expect('rng' in viewFor(mkGame(2), 'p0')).toBe(false);
  });
  it('déplacer vers le coffre ne laisse aucune trace dans la vue adverse (hors baisse de la réserve visible)', () => {
    const s = mkGame(2);
    const r = applyAction(s, { type: 'moveResources', player: 'p0', resource: 'wood', amount: 2 });
    if (!r.ok) throw new Error(r.error);
    const v = viewFor(r.state, 'p1');
    expect(JSON.stringify(v.players[0])).not.toContain('vault');
    expect(v.log.join(' ')).not.toMatch(/coffre|vault/i);
    expect(r.state.log.join(' ')).not.toMatch(/\b2\b.*(coffre|bois)/i);
  });
  it('un tiers ne voit pas le pendingTrade', () => {
    const s = mkGame(3);
    s.pendingTrade = { from: 'p0', to: 'p1', give: { wood: 1 }, get: {} };
    expect(viewFor(s, 'p2').pendingTrade).toBeNull();
    expect(viewFor(s, 'p1').pendingTrade).not.toBeNull();
    expect(viewFor(s, 'p0').pendingTrade).not.toBeNull();
  });
});
