import { describe, it, expect } from 'vitest';
import { produceFor } from '../src/economy';
import { mkGame, tileAt } from './helpers';

function own(s: ReturnType<typeof mkGame>, id: string, spots: [number, number, 'forest' | 'plain' | 'hill' | 'mountain'][], declined = false) {
  for (const t of s.tiles) if (t.owner === id) { t.owner = null; t.troops = 0; }
  for (const [q, r, terrain] of spots) {
    const t = tileAt(s, q, r);
    t.terrain = terrain; t.owner = id; t.troops = 1; t.declined = declined;
  }
}

describe('production', () => {
  it('Fermiers : plaine ×2', () => {
    const s = mkGame(); s.players[0].peopleId = 'fermiers';
    own(s, 'p0', [[0, 0, 'plain'], [1, 0, 'plain'], [0, 1, 'forest']]);
    expect(produceFor(s, 'p0')).toEqual({ wheat: 4, wood: 1, stone: 0, iron: 0 });
  });
  it('Sylvains : montagne ne produit rien', () => {
    const s = mkGame(); s.players[0].peopleId = 'sylvains';
    own(s, 'p0', [[0, 0, 'mountain']]);
    expect(produceFor(s, 'p0').iron).toBe(0);
  });
  it('cases déclinées : moitié arrondie bas', () => {
    const s = mkGame(); s.players[0].peopleId = 'fermiers';
    own(s, 'p0', [[0, 0, 'forest'], [1, 0, 'forest'], [0, 1, 'forest']], true);
    expect(produceFor(s, 'p0').wood).toBe(1);
  });
  it('sans case : sac vide', () => {
    const s = mkGame(); own(s, 'p0', []);
    expect(produceFor(s, 'p0')).toEqual({ wood: 0, wheat: 0, stone: 0, iron: 0 });
  });
});
