import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import { viewFor } from '../src/view';
import { tileOptions } from '../src/options';
import { hexKey, neighbors } from '../src/board';
import { mkGame, tileAt } from './helpers';

const known = (v: ReturnType<typeof viewFor>, q: number, r: number) => v.tiles.find((t) => hexKey(t.hex) === `${q},${r}`)!;

describe('brouillard de guerre', () => {
  it('départ : ma case et ses voisines visibles, le reste caché sans fuite', () => {
    const s = mkGame(2);
    const mine = s.tiles.find((t) => t.owner === 'p0')!.hex;
    const v = viewFor(s, 'p0');
    expect(known(v, mine.q, mine.r).known).toBe('visible');
    const far = known(v, 0, 0);
    expect(far.known).toBe('hidden');
    expect(far.terrain).toBeNull();
    expect(far.owner).toBeNull();
    // la case de départ adverse n'apparaît pas
    const theirs = s.tiles.find((t) => t.owner === 'p1')!.hex;
    expect(known(v, theirs.q, theirs.r).known).toBe('hidden');
    expect(known(v, theirs.q, theirs.r).troops).toBe(0);
  });
  it('s’étendre révèle les nouvelles voisines et elles restent connues', () => {
    const s = mkGame(2);
    const mine = s.tiles.find((t) => t.owner === 'p0')!.hex;
    s.players[0].troopsInReserve = 5;
    const nb = neighbors(mine).map(hexKey);
    const t = s.tiles.find((x) => !x.owner && nb.includes(hexKey(x.hex)))!;
    const r = applyAction(s, { type: 'expand', player: 'p0', to: t.hex, troops: 3 });
    if (!r.ok) throw new Error(r.error);
    const before = viewFor(s, 'p0').tiles.filter((x) => x.known !== 'hidden').length;
    expect(viewFor(r.state, 'p0').tiles.filter((x) => x.known !== 'hidden').length).toBeGreaterThan(before);
  });
  it('une case découverte puis hors de vue garde son terrain mais plus son propriétaire', () => {
    const s = mkGame(2);
    const spot = tileAt(s, 0, 0);
    s.explored['p0'].push(hexKey(spot.hex));
    spot.owner = 'p1'; spot.troops = 4;
    const t = known(viewFor(s, 'p0'), 0, 0);
    expect(t.known).toBe('explored');
    expect(t.terrain).toBe(spot.terrain);
    expect(t.owner).toBeNull();
    expect(t.troops).toBe(0);
  });
  it('Nomades voient à 2 cases', () => {
    const s = mkGame(2); s.players[0].peopleId = 'nomades';
    const mine = s.tiles.find((t) => t.owner === 'p0')!.hex;
    const v = viewFor(s, 'p0');
    const two = v.tiles.filter((t) => t.known === 'visible');
    const one = viewFor({ ...s, players: s.players.map((p) => ({ ...p, peopleId: 'fermiers' as const })) }, 'p0').tiles.filter((t) => t.known === 'visible');
    expect(two.length).toBeGreaterThan(one.length);
    expect(known(v, mine.q, mine.r).known).toBe('visible');
  });
  it('la vue ne contient pas la carte explorée des autres', () => {
    expect(JSON.stringify(viewFor(mkGame(2), 'p0'))).not.toContain('explored');
  });
});

describe('options sur le plateau', () => {
  it('liste les cases à prendre, avec le minimum de troupes et si on peut payer', () => {
    const s = mkGame(2);
    const mine = s.tiles.find((t) => t.owner === 'p0')!;
    s.players[0].troopsInReserve = 1;
    const opts = tileOptions(viewFor(s, 'p0'));
    expect(opts.length).toBeGreaterThan(0);
    for (const o of opts) {
      expect(o.kind).toBe('take');
      expect(o.minTroops).toBeGreaterThanOrEqual(1);
      expect(o.affordable).toBe(o.minTroops <= 1);
    }
    expect(opts.some((o) => hexKey(o.hex) === hexKey(mine.hex))).toBe(false);
  });
  it('propose l’attaque d’une case adverse voisine', () => {
    const s = mkGame(2);
    for (const t of s.tiles) { t.owner = null; t.troops = 0; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 0, 0).troops = 1;
    tileAt(s, 1, 0).owner = 'p1'; tileAt(s, 1, 0).troops = 2;
    s.players[0].troopsInReserve = 3;
    s.explored['p0'] = [];
    const opts = tileOptions(viewFor(s, 'p0'));
    expect(opts.find((o) => hexKey(o.hex) === '1,0')).toMatchObject({ kind: 'attack', affordable: true });
  });
  it('hors de mon tour : aucune option', () => {
    expect(tileOptions(viewFor(mkGame(2), 'p1'))).toEqual([]);
  });
});

describe('déclin et brouillard', () => {
  it('refuse une case de départ hors de vue, sans révéler son occupation', () => {
    const s = mkGame(2);
    const theirs = s.tiles.find((t) => t.owner === 'p1')!.hex;
    const free = s.players[1].peopleId === 'sylvains' ? 'fermiers' : 'sylvains';
    const r = applyAction(s, { type: 'decline', player: 'p0', newPeople: s.players[0].peopleId === free ? 'orques' : free, startHex: theirs });
    expect(r).toEqual({ ok: false, error: 'Choisissez une case visible' });
  });
});
