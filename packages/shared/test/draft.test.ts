import { describe, it, expect } from 'vitest';
import { drawOffers } from '../src/index';

describe('drawOffers', () => {
  it('3 offres distinctes', () => {
    const { offers } = drawOffers(1, []);
    expect(offers).toHaveLength(3);
    expect(new Set(offers).size).toBe(3);
  });
  it('2 offres quand 4 peuples sont pris, jamais un peuple pris', () => {
    const taken = ['nains', 'orques', 'fermiers', 'nomades'] as const;
    const { offers } = drawOffers(1, [...taken]);
    expect(offers).toHaveLength(2);
    for (const o of offers) expect(taken).not.toContain(o);
  });
  it('déterministe', () => {
    expect(drawOffers(5, [])).toEqual(drawOffers(5, []));
  });
  it('valeurs identiques à l’ancien moteur (golden)', () => {
    expect(drawOffers(42, [])).toEqual({ offers: ['nomades', 'nains', 'orques'], rng: 1199730185 });
    expect(drawOffers(1, ['nains'])).toEqual({ offers: ['marchands', 'sylvains', 'nomades'], rng: 1199730144 });
  });
});
