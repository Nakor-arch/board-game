import { describe, it, expect } from 'vitest';
import { CARDS } from '@boardgame/hexfight';
import { describeCard, describeEffect } from '../../src/games/hexfight/cardText';

describe('cardText', () => {
  it('chaque carte a un texte sans undefined ni NaN', () => {
    for (const c of Object.values(CARDS)) {
      const t = describeCard(c);
      expect(t, c.id).not.toMatch(/undefined|NaN/);
      if (c.type === 'spell' || c.battlecry || c.keywords?.length) expect(t.length).toBeGreaterThan(0);
    }
  });
  it('spot-checks', () => {
    expect(describeCard(CARDS.eclair)).toMatch(/3.*dégâts/);
    expect(describeCard(CARDS.sentinelle)).toContain('Provocation');
    expect(describeCard(CARDS.cavalier)).toContain('Charge');
    expect(describeCard(CARDS['seigneur-orque'])).toContain('Cri de guerre');
    expect(describeCard(CARDS.floraison)).toMatch(/Invoque 2 Rejeton/);
    expect(describeCard(CARDS.soldat)).toBe('');
  });
  it('couvre tous les kinds', () => {
    expect(describeEffect({ kind: 'damage', amount: 2, target: 'allEnemyMinions' })).toMatch(/tous les serviteurs/);
    expect(describeEffect({ kind: 'heal', amount: 3, target: 'friendlyAny' })).toBe('Soigne 3');
    expect(describeEffect({ kind: 'buff', attack: 2, health: 2, target: 'friendlyMinion' })).toBe('+2/+2 à un serviteur allié');
    expect(describeEffect({ kind: 'draw', amount: 2 })).toBe('Pioche 2 cartes');
    expect(describeEffect({ kind: 'armor', amount: 2 })).toBe('+2 armure');
  });
});
