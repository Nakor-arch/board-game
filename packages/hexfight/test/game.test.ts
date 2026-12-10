import { describe, it, expect } from 'vitest';
import { PEOPLE_IDS } from '@boardgame/shared';
import { HERO_HP, PEOPLE_DECKS, START_HAND, applyAction, newGame } from '../src/index';
import { mkState } from './helpers';

const players = (n: number) => Array.from({ length: n }, (_, i) => ({ id: `p${i}`, name: `P${i}`, isAI: false }));

describe('newGame', () => {
  it('déterministe par graine', () => {
    expect(mkState(2, 5)).toEqual(mkState(2, 5));
    expect(mkState(2, 5).players[0].hand).not.toEqual(mkState(2, 6).players[0].hand);
  });
  it('2 à 4 joueurs, pas 1 ni 5', () => {
    for (const n of [2, 3, 4]) expect(mkState(n).players).toHaveLength(n);
    expect(() => newGame({ seed: 1, players: players(1) })).toThrow();
    expect(() => newGame({ seed: 1, players: players(5) })).toThrow();
  });
  it('état initial sans draft', () => {
    const s = mkState(3);
    expect(s.phase).toBe('play');
    expect(s.current).toBe(0);
    expect(s.players[0].maxMana).toBe(1);
    expect(s.players[0].mana).toBe(1);
    expect(s.players[0].hp).toBe(HERO_HP);
    expect(s.players[0].hand).toHaveLength(START_HAND + 1);
    expect(s.players[1].hand).toHaveLength(START_HAND);
    const all = [...s.players[0].hand, ...s.players[0].deck].sort();
    expect(all).toEqual([...PEOPLE_DECKS[s.players[0].peopleId]].sort());
  });
  it('draft : 3 offres puis choix un à un jusqu’à la partie', () => {
    let s = newGame({ seed: 3, players: players(4), draft: true });
    expect(s.phase).toBe('draft');
    expect(s.draft!.offers).toHaveLength(3);
    const taken: string[] = [];
    for (let i = 0; i < 4; i++) {
      const pick = s.draft!.offers[0];
      const bad = taken[0];
      if (bad) {
        const r = applyAction(s, { type: 'choosePeople', player: `p${i}`, peopleId: bad as never });
        expect(r.ok).toBe(false);
      }
      const res = applyAction(s, { type: 'choosePeople', player: `p${i}`, peopleId: pick });
      expect(res.ok).toBe(true);
      if (res.ok) s = res.state;
      taken.push(pick);
    }
    expect(new Set(s.players.map((p) => p.peopleId)).size).toBe(4);
    expect(s.phase).toBe('play');
    expect(s.players.every((p) => p.hand.length >= START_HAND)).toBe(true);
    for (const p of s.players) expect(PEOPLE_IDS).toContain(p.peopleId);
  });
  it('mauvais joueur ou peuple non proposé refusés en draft', () => {
    const s = newGame({ seed: 3, players: players(2), draft: true });
    expect(applyAction(s, { type: 'choosePeople', player: 'p1', peopleId: s.draft!.offers[0] }).ok).toBe(false);
    const absent = PEOPLE_IDS.find((p) => !s.draft!.offers.includes(p))!;
    expect(applyAction(s, { type: 'choosePeople', player: 'p0', peopleId: absent }).ok).toBe(false);
  });
});
