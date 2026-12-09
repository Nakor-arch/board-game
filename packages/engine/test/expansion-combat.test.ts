import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import { resolveCombat } from '../src/combat';
import { rollDie } from '../src/rng';
import type { GameState } from '../src/types';
import { mkGame, tileAt } from './helpers';

const ok = (s: GameState, a: Parameters<typeof applyAction>[1]) => {
  const r = applyAction(s, a);
  if (!r.ok) throw new Error(r.error);
  return r.state;
};

function arena() {
  const s = mkGame(2);
  for (const t of s.tiles) { t.owner = null; t.troops = 0; t.declined = false; t.terrain = 'plain'; }
  s.players[0].peopleId = 'marchands'; s.players[1].peopleId = 'sylvains';
  const a = tileAt(s, 0, 0); a.owner = 'p0'; a.troops = 1;
  const d = tileAt(s, 1, 0); d.owner = 'p1'; d.troops = 2; d.terrain = 'hill';
  s.players[0].troopsInReserve = 6;
  return s;
}
/** Cherche un seed dont les deux premiers jets valent (x, y). */
function seedFor(x: number, y: number): number {
  for (let seed = 1; seed < 100000; seed++) {
    const [d1, s1] = rollDie(seed); const [d2] = rollDie(s1);
    if (d1 === x && d2 === y) return seed;
  }
  throw new Error('seed introuvable');
}

describe('expansion', () => {
  it('prend une plaine avec 1 troupe', () => {
    const n = ok(arena(), { type: 'expand', player: 'p0', to: { q: 0, r: 1 }, troops: 1 });
    expect(tileAt(n, 0, 1).owner).toBe('p0');
    expect(n.players[0].troopsInReserve).toBe(5);
  });
  it('montagne : 2 troupes refusées, 3 acceptées', () => {
    const s = arena(); tileAt(s, 0, 1).terrain = 'mountain';
    expect(applyAction(s, { type: 'expand', player: 'p0', to: { q: 0, r: 1 }, troops: 2 }).ok).toBe(false);
    expect(applyAction(s, { type: 'expand', player: 'p0', to: { q: 0, r: 1 }, troops: 3 }).ok).toBe(true);
  });
  it('Sylvains ignorent la défense des forêts', () => {
    const s = arena(); s.current = 1; s.players[1].troopsInReserve = 3; tileAt(s, 2, 0).terrain = 'forest';
    expect(applyAction(s, { type: 'expand', player: 'p1', to: { q: 2, r: 0 }, troops: 1 }).ok).toBe(true);
  });
  it('refuse case non adjacente, occupée, ou plus de troupes que la réserve', () => {
    const s = arena();
    expect(applyAction(s, { type: 'expand', player: 'p0', to: { q: 3, r: 0 }, troops: 1 }).ok).toBe(false);
    expect(applyAction(s, { type: 'expand', player: 'p0', to: { q: 1, r: 0 }, troops: 1 }).ok).toBe(false);
    expect(applyAction(s, { type: 'expand', player: 'p0', to: { q: 0, r: 1 }, troops: 9 }).ok).toBe(false);
  });
  it('Nomades : saut à distance 2 une fois par tour', () => {
    const s = arena(); s.players[0].peopleId = 'nomades';
    const n = ok(s, { type: 'expand', player: 'p0', to: { q: 0, r: 2 }, troops: 1 });
    expect(applyAction(n, { type: 'expand', player: 'p0', to: { q: -2, r: 0 }, troops: 1 }).ok).toBe(false);
  });
  it('Nomades : 3 troupes max par case', () => {
    const s = arena(); s.players[0].peopleId = 'nomades';
    expect(applyAction(s, { type: 'expand', player: 'p0', to: { q: 0, r: 1 }, troops: 4 }).ok).toBe(false);
  });
});

describe('combat', () => {
  it('égalité : le défenseur gagne', () => {
    expect(resolveCombat({ attackTotalBase: 5, defenseTotalBase: 5, rng: seedFor(3, 3) }).attackerWins).toBe(false);
  });
  it('exemple du livret : 4 engagées contre colline à 2 troupes, jets 3 et 5', () => {
    const s = arena(); s.rng = seedFor(3, 5); s.players[0].peopleId = 'nains';
    const n = ok(s, { type: 'attack', player: 'p0', target: { q: 1, r: 0 }, troops: 4, ironPairs: 0 });
    expect(tileAt(n, 1, 0).owner).toBe('p1');
    expect(tileAt(n, 1, 0).troops).toBe(1);
    expect(n.players[0].troopsInReserve).toBe(2);
  });
  it("l'attaquant vainqueur prend la case avec ses troupes restantes", () => {
    const s = arena(); s.rng = seedFor(6, 1);
    const n = ok(s, { type: 'attack', player: 'p0', target: { q: 1, r: 0 }, troops: 4, ironPairs: 0 });
    expect(tileAt(n, 1, 0).owner).toBe('p0');
    expect(tileAt(n, 1, 0).troops).toBe(3);
  });
  it('Orques gagnants ne perdent rien', () => {
    const s = arena(); s.rng = seedFor(6, 1); s.players[0].peopleId = 'orques';
    const n = ok(s, { type: 'attack', player: 'p0', target: { q: 1, r: 0 }, troops: 4, ironPairs: 0 });
    expect(tileAt(n, 1, 0).troops).toBe(4);
  });
  it('2 fers = +1 au jet et sont dépensés', () => {
    const s = arena(); s.rng = seedFor(3, 5); s.players[0].peopleId = 'nains'; s.players[0].reserve.iron = 2;
    // 4+3+1 = 8 contre 2+1+5 + 1 (Nains n'est pas défenseur ici) = 8 → égalité, défenseur gagne ; sans fer : 7 < 8
    const n = ok(s, { type: 'attack', player: 'p0', target: { q: 1, r: 0 }, troops: 4, ironPairs: 1 });
    expect(n.players[0].reserve.iron).toBe(0);
  });
  it.each([
    ['0 troupe', { troops: 0, ironPairs: 0 }],
    ['plus que la réserve', { troops: 7, ironPairs: 0 }],
    ['fer manquant', { troops: 2, ironPairs: 1 }],
  ])('refuse %s sans effet', (_n, extra) => {
    const s = arena(); const before = JSON.stringify(s);
    expect(applyAction(s, { type: 'attack', player: 'p0', target: { q: 1, r: 0 }, ...extra }).ok).toBe(false);
    expect(JSON.stringify(s)).toBe(before);
  });
  it('refuse case non voisine, neutre ou sa propre case', () => {
    const s = arena(); tileAt(s, 3, 0).owner = 'p1'; tileAt(s, 3, 0).troops = 1;
    for (const target of [{ q: 3, r: 0 }, { q: 0, r: 1 }, { q: 0, r: 0 }])
      expect(applyAction(s, { type: 'attack', player: 'p0', target, troops: 1, ironPairs: 0 }).ok).toBe(false);
  });
});
