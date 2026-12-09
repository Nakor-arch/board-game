import { describe, it, expect } from 'vitest';
import { newGame } from '@boardgame/engine';
import { GameController } from '../src/controller';

const make = (ai = 1) =>
  new GameController(
    newGame({ seed: 4, difficulty: 'normal', players: [{ id: 'human', name: 'Moi', isAI: false }, ...Array.from({ length: ai }, (_, i) => ({ id: 'ai' + i, name: 'IA' + i, isAI: true }))] }),
    'human',
  );

describe('GameController', () => {
  it('après endTurn de l’humain, les IA jouent et c’est de nouveau à l’humain', () => {
    const c = make();
    expect(c.dispatch({ type: 'endTurn', player: 'human' })).toBeNull();
    expect(c.view.players[c.view.current].id).toBe('human');
    expect(c.view.round).toBe(2);
  });
  it('une action refusée renvoie un message et ne change rien', () => {
    const c = make(); const before = JSON.stringify(c.view);
    expect(c.dispatch({ type: 'recruit', player: 'human', count: 99 })).toMatch(/\S/);
    expect(JSON.stringify(c.view)).toBe(before);
  });
  it('la vue ne contient jamais le coffre de l’IA', () => {
    const c = make(2);
    c.dispatch({ type: 'endTurn', player: 'human' });
    for (const p of c.view.players.filter((x) => x.id !== 'human')) expect('vault' in p).toBe(false);
  });
  it('la partie finit après 12 tours', () => {
    const c = make(3);
    for (let i = 0; i < 12 && !c.view.finished; i++) c.dispatch({ type: 'endTurn', player: 'human' });
    expect(c.view.finished).toBe(true);
  });
  it('timeout humain enchaîne comme endTurn', () => {
    const c = make();
    c.dispatch({ type: 'timeout', player: 'human' });
    expect(c.view.round).toBe(2);
  });
  it('une offre à l’IA est traitée sans erreur', () => {
    const c = make();
    const err = c.dispatch({ type: 'proposeTrade', player: 'human', to: 'ai0', give: { wood: 1 }, get: { wheat: 1 } });
    expect(typeof err === 'string' || err === null).toBe(true);
    expect(c.view.pendingTrade).toBeNull();
  });
});
