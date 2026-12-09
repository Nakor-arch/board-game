import { describe, it, expect } from 'vitest';
import { nextRandom, rollDie } from '../src/rng';

describe('rng', () => {
  it('est déterministe', () => {
    expect(nextRandom(42)).toEqual(nextRandom(42));
  });
  it('rollDie ne sort que 1..6 et couvre les six faces', () => {
    let seed = 7;
    const seen = new Set<number>();
    for (let i = 0; i < 1000; i++) {
      const [f, s] = rollDie(seed);
      expect(f).toBeGreaterThanOrEqual(1);
      expect(f).toBeLessThanOrEqual(6);
      seen.add(f);
      seed = s;
    }
    expect(seen.size).toBe(6);
  });
});
