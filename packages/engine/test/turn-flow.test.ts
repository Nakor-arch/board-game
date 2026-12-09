import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import { computeScores, winnerOf } from '../src/scoring';
import { PEOPLE_IDS } from '../src/peoples';
import { emptyBag } from '../src/types';
import type { GameState } from '../src/types';
import { hexKey, neighbors } from '../src/board';
import { mkGame, tileAt } from './helpers';

const near = (s: GameState, id = 'p0') => {
  const mine = s.tiles.find((t) => t.owner === id)!.hex;
  return neighbors(mine).find((h) => s.tiles.some((t) => hexKey(t.hex) === hexKey(h) && !t.owner))!;
};

const ok = (s: GameState, a: Parameters<typeof applyAction>[1]) => {
  const r = applyAction(s, a);
  if (!r.ok) throw new Error(r.error);
  return r.state;
};
const cur = (s: GameState) => s.players[s.current].id;

describe('fin de tour', () => {
  it('passe au joueur suivant et lui donne sa production', () => {
    const s = mkGame(2);
    const before = s.players[1].reserve.wheat;
    const n = ok(s, { type: 'endTurn', player: 'p0' });
    expect(cur(n)).toBe('p1');
    expect(n.players[1].reserve.wheat + n.players[1].reserve.wood + n.players[1].reserve.stone + n.players[1].reserve.iron)
      .toBeGreaterThan(before + 2);
  });
  it('12 tours puis finished', () => {
    let s = mkGame(2);
    for (let i = 0; i < 24; i++) {
      expect(s.finished).toBe(false);
      s = ok(s, { type: 'endTurn', player: cur(s) });
    }
    expect(s.finished).toBe(true);
    expect(s.round).toBeLessThanOrEqual(12);
    expect(applyAction(s, { type: 'endTurn', player: 'p0' }).ok).toBe(false);
  });
  it('timeout annule une offre en attente', () => {
    const s = mkGame(2);
    s.pendingTrade = { from: 'p0', to: 'p1', give: { wood: 1 }, get: {} };
    expect(ok(s, { type: 'timeout', player: 'p0' }).pendingTrade).toBeNull();
  });
  it('timeout sans action ne plante pas', () => {
    expect(cur(ok(mkGame(3), { type: 'timeout', player: 'p0' }))).toBe('p1');
  });
  it('réinitialise déclin et saut du nouveau joueur', () => {
    const s = mkGame(2); s.players[1].usedDeclineThisTurn = true; s.players[1].jumpUsed = true;
    const n = ok(s, { type: 'endTurn', player: 'p0' });
    expect(n.players[1].usedDeclineThisTurn).toBe(false);
    expect(n.players[1].jumpUsed).toBe(false);
  });
});

describe('déclin', () => {
  const free = (s: GameState) => PEOPLE_IDS.find((p) => !s.players.some((x) => x.peopleId === p))!;
  it('conserve les cases, vide les troupes, garde les ressources', () => {
    const s = mkGame(2);
    const mine = s.tiles.find((t) => t.owner === 'p0')!;
    s.players[0].troopsInReserve = 5; const res = { ...s.players[0].reserve };
    const start = near(s);
    const n = ok(s, { type: 'decline', player: 'p0', newPeople: free(s), startHex: start });
    const old = n.tiles.find((t) => t.hex.q === mine.hex.q && t.hex.r === mine.hex.r)!;
    expect(old.owner).toBe('p0'); expect(old.declined).toBe(true); expect(old.troops).toBe(1);
    expect(n.players[0].troopsInReserve).toBe(0);
    expect(n.players[0].reserve).toEqual(res);
    expect(n.players[0].declinedCount).toBe(1);
    expect(tileAt(n, start.q, start.r).owner).toBe('p0'); expect(tileAt(n, start.q, start.r).declined).toBe(false);
  });
  it('un seul déclin par tour', () => {
    const s = mkGame(2);
    const n = ok(s, { type: 'decline', player: 'p0', newPeople: free(s), startHex: near(s) });
    expect(applyAction(n, { type: 'decline', player: 'p0', newPeople: n.players[1].peopleId, startHex: near(n) }).ok).toBe(false);
  });
  it('refuse sans peuple libre, case occupée ou inexistante, sans effet', () => {
    const s = mkGame(2);
    const before = JSON.stringify(s);
    expect(applyAction(s, { type: 'decline', player: 'p0', newPeople: s.players[1].peopleId, startHex: near(s) }).ok).toBe(false);
    expect(applyAction(s, { type: 'decline', player: 'p0', newPeople: free(s), startHex: s.tiles.find((t) => t.owner === 'p1')!.hex }).ok).toBe(false);
    expect(applyAction(s, { type: 'decline', player: 'p0', newPeople: free(s), startHex: { q: 9, r: 9 } }).ok).toBe(false);
    expect(JSON.stringify(s)).toBe(before);
  });
});

describe('score', () => {
  it('cases + groupes de 4 ressources + déclins', () => {
    const s = mkGame(2);
    for (const t of s.tiles) { t.owner = null; t.troops = 0; }
    for (let i = 0; i < 5; i++) { s.tiles[i].owner = 'p0'; s.tiles[i].troops = 1; }
    s.players[0].reserve = { ...emptyBag(), wood: 5 }; s.players[0].vault = { ...emptyBag(), iron: 4 };
    s.players[0].declinedCount = 1;
    expect(computeScores(s).find((x) => x.playerId === 'p0')!.score).toBe(5 + 2 + 2);
  });
  it('plafonne à 3 déclins comptés', () => {
    const s = mkGame(2); for (const t of s.tiles) { t.owner = null; }
    s.players[0].reserve = emptyBag(); s.players[0].declinedCount = 7;
    expect(computeScores(s).find((x) => x.playerId === 'p0')!.score).toBe(6);
  });
  it('égalité : plus de cases gagne', () => {
    const s = mkGame(2); for (const t of s.tiles) { t.owner = null; }
    for (let i = 0; i < 4; i++) s.tiles[i].owner = 'p0';
    s.players[0].reserve = emptyBag(); s.players[1].reserve = emptyBag();
    s.players[0].declinedCount = 0; s.players[1].declinedCount = 2; // p1 : 0 case + 4 = 4 ; p0 : 4
    for (let i = 4; i < 4; i++) s.tiles[i].owner = 'p1';
    expect(winnerOf(s)).toBe('p0');
  });
});
