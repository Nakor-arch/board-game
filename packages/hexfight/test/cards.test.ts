import { describe, it, expect } from 'vitest';
import { PEOPLE_IDS } from '@boardgame/shared';
import { CARDS, DECK_SIZE, HERO_POWERS, MAX_MANA, PEOPLE_DECKS, buildDeck } from '../src/index';

describe('cartes et decks', () => {
  it('chaque deck a DECK_SIZE cartes existantes, sans jeton', () => {
    for (const p of PEOPLE_IDS) {
      expect(PEOPLE_DECKS[p]).toHaveLength(DECK_SIZE);
      for (const id of PEOPLE_DECKS[p]) {
        expect(CARDS[id], id).toBeDefined();
        expect(CARDS[id].token).toBeFalsy();
      }
    }
  });
  it('3 cartes signature du peuple et 17 communes par deck', () => {
    for (const p of PEOPLE_IDS) {
      const d = PEOPLE_DECKS[p].map((id) => CARDS[id]);
      expect(d.filter((c) => c.peopleId === p)).toHaveLength(3);
      expect(d.filter((c) => c.peopleId === null)).toHaveLength(17);
    }
  });
  it('données cohérentes', () => {
    for (const c of Object.values(CARDS)) {
      expect(c.cost).toBeLessThanOrEqual(MAX_MANA);
      if (c.type === 'minion') { expect(c.attack).toBeGreaterThan(0); expect(c.health).toBeGreaterThan(0); }
      else expect(c.effect).toBeDefined();
      const eff = c.effect ?? c.battlecry;
      if (eff?.kind === 'summon') expect(CARDS[eff.cardId]?.token).toBe(true);
    }
  });
  it('pouvoirs pour les 6 peuples', () => {
    for (const p of PEOPLE_IDS) expect(HERO_POWERS[p]).toBeDefined();
  });
  it('buildDeck renvoie une copie', () => {
    const d = buildDeck('orques');
    d.pop();
    expect(PEOPLE_DECKS.orques).toHaveLength(DECK_SIZE);
  });
});
