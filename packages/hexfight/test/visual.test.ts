import { describe, it, expect } from 'vitest';
import { AMBIENT, TABLE_ART, diffViews, particlesFor, sectorsFor, shakeIntensity, shakeOffsets } from '../src/index';
import type { Change, PeopleId } from '../src/index';
import { mk, mkState, v } from './presentationHelpers';

describe('calculs visuels purs', () => {
  it('secteurs : moi en bas, parts égales, aucun chevauchement', () => {
    for (const n of [2, 3, 4]) {
      const secs = sectorsFor(n);
      expect(secs[0].pos).toBe('mine');
      expect(secs.reduce((a, s) => a + s.width, 0)).toBe(360);
      expect(new Set(secs.map((s) => s.pos)).size).toBe(secs.length);
    }
    expect(sectorsFor(4).map((s) => s.pos)).toEqual(['mine', 'left', 'top', 'right']);
  });
  it('particules : déterministes, dans le disque du dessus, densité proportionnelle', () => {
    const R = (TABLE_ART.surface / TABLE_ART.canvas) * 100;
    for (const people of Object.keys(AMBIENT) as PeopleId[]) for (const sec of sectorsFor(4)) {
      const a = particlesFor(people, sec);
      expect(particlesFor(people, sec)).toEqual(a);
      expect(a).toHaveLength(12);
      for (const p of a) expect(Math.hypot(p.left - 50, p.top - 50)).toBeLessThanOrEqual(R * 0.92 + 1e-9);
    }
    expect(particlesFor('nains', sectorsFor(2)[0], 0)).toHaveLength(0);
    expect(particlesFor('nains', sectorsFor(2)[0], 0.5)).toHaveLength(12);
  });
  it('différences de vues : dégâts, soins, mort, nouveaux serviteurs', () => {
    const s = mkState(); const t = structuredClone(s);
    t.players[1].hp -= 3; t.players[0].board = [mk(9)];
    const d = diffViews(v(s), v(t));
    expect(d.changes).toEqual([{ target: { kind: 'hero', player: 'ai0' }, delta: -3, dead: false }]);
    expect(d.newMinions).toEqual([9]);
    const u = structuredClone(t); u.players[0].board = [];
    expect(diffViews(v(t), v(u)).changes).toEqual([{ target: { kind: 'minion', uid: 9 }, delta: -3, dead: true }]);
  });
  it('secousse : intensité croissante, plafonnée, décalages qui partent et reviennent à zéro', () => {
    const dmg = (n: number, kind: 'hero' | 'minion' = 'minion', dead = false): Change => ({ target: kind === 'hero' ? { kind, player: 'ai0' } : { kind, uid: 1 }, delta: -n, dead });
    expect(shakeIntensity([])).toBe(0);
    expect(shakeIntensity([dmg(1)])).toBeLessThan(shakeIntensity([dmg(5)]));
    expect(shakeIntensity([dmg(99, 'hero', true)])).toBe(16);
    const o = shakeOffsets(8);
    expect(o[0]).toEqual({ x: 0, y: 0 });
    expect(o[o.length - 1]).toEqual({ x: 0, y: 0 });
    expect(o).toHaveLength(11);
  });
});
