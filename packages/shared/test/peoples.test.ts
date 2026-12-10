import { describe, it, expect } from 'vitest';
import { PEOPLE_IDS, PEOPLE_IDENTITY } from '../src/index';

describe('peuples', () => {
  it('6 ids uniques', () => {
    expect(PEOPLE_IDS).toHaveLength(6);
    expect(new Set(PEOPLE_IDS).size).toBe(6);
  });
  it('chaque identité est cohérente', () => {
    for (const id of PEOPLE_IDS) {
      const p = PEOPLE_IDENTITY[id];
      expect(p.id).toBe(id);
      expect(p.name.length).toBeGreaterThan(0);
      expect(p.color).toMatch(/^#[0-9a-f]{6}$/);
    }
  });
  it('couleurs distinctes', () => {
    expect(new Set(PEOPLE_IDS.map((i) => PEOPLE_IDENTITY[i].color)).size).toBe(6);
  });
});
