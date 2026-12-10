import { describe, it, expect } from 'vitest';
import { nextRandom, rollDie } from '../src/index';

describe('rng', () => {
  it('est déterministe et dans [0,1)', () => {
    const [v, s] = nextRandom(1);
    expect(v).toBeGreaterThanOrEqual(0);
    expect(v).toBeLessThan(1);
    expect(nextRandom(1)).toEqual([v, s]);
  });
  it('graines différentes, valeurs différentes', () => {
    expect(nextRandom(1)[0]).not.toBe(nextRandom(2)[0]);
  });
  it('rollDie donne un entier de 1 à 6', () => {
    let seed = 7;
    for (let i = 0; i < 200; i++) {
      const [d, s] = rollDie(seed);
      seed = s;
      expect(Number.isInteger(d) && d >= 1 && d <= 6).toBe(true);
    }
  });
  it('valeurs identiques à l’ancien moteur (golden)', () => {
    expect(nextRandom(42)).toEqual([0.6011037519201636, 1831565855]);
  });
});
