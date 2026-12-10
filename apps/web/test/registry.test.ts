import { describe, it, expect } from 'vitest';
import { GAMES } from '../src/games/registry';

describe('registre', () => {
  it('liste SmallCatan puis HexFight', () => {
    expect(GAMES.map((g) => g.id)).toEqual(['smallcatan', 'hexfight']);
    expect(new Set(GAMES.map((g) => g.id)).size).toBe(GAMES.length);
  });
  it('disponibilité', () => {
    expect(GAMES.find((g) => g.id === 'smallcatan')!.available).toBe(true);
    expect(GAMES.find((g) => g.id === 'hexfight')!.available).toBe(false);
  });
});
