import { describe, it, expect } from 'vitest';
import { checkAction, tileOptions } from '../src/options';
import { viewFor } from '../src/view';
import { hexKey } from '../src/board';
import { mkGame, tileAt } from './helpers';

describe('options sur le plateau', () => {
  it('liste les cases à prendre avec le minimum de troupes et si on peut payer', () => {
    const s = mkGame(2); s.players[0].troopsInReserve = 1;
    const mine = s.tiles.find((t) => t.owner === 'p0')!;
    const opts = tileOptions(viewFor(s, 'p0'));
    expect(opts.length).toBeGreaterThan(0);
    for (const o of opts) {
      expect(o.kind).toBe('take');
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
    expect(tileOptions(viewFor(s, 'p0')).find((o) => hexKey(o.hex) === '1,0')).toMatchObject({ kind: 'attack', affordable: true });
  });
  it('hors de mon tour ou hors de l’étape de conquête : aucune option', () => {
    expect(tileOptions(viewFor(mkGame(2), 'p1'))).toEqual([]);
    expect(tileOptions(viewFor(mkGame(2, 1, 'recruit'), 'p0'))).toEqual([]);
  });
  it('checkAction donne la raison du refus', () => {
    const s = mkGame(2, 1, 'recruit'); s.players[0].peopleId = 'marchands'; s.players[0].reserve = { wood: 0, wheat: 0, stone: 0, iron: 0 };
    expect(checkAction(viewFor(s, 'p0'), { type: 'recruit', player: 'p0', count: 1 })).toMatch(/insuffisantes/);
    const ready = mkGame(2, 1, 'recruit'); ready.players[0].peopleId = 'marchands';
    expect(checkAction(viewFor(ready, 'p0'), { type: 'recruit', player: 'p0', count: 1 })).toBeNull();
  });
});
