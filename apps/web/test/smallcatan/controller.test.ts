import { describe, it, expect } from 'vitest';
import { newGame, placementSpots } from '@boardgame/engine';
import { GameController } from '../../src/games/smallcatan/controller';

const make = (ai = 1) =>
  new GameController(
    newGame({ seed: 4, players: [{ id: 'human', name: 'Moi', isAI: false }, ...Array.from({ length: ai }, (_, i) => ({ id: 'ai' + i, name: 'IA' + i, isAI: true }))] }),
    'human',
  );
/** Fait jouer le tour de l'humain à vide : pioche, pose, passe les étapes. */
function playTurn(c: GameController) {
  expect(c.dispatch({ type: 'drawTile', player: 'human', pile: 0 })).toBeNull();
  expect(c.dispatch({ type: 'placeTile', player: 'human', to: placementSpots(c.view.tiles, c.view.cols, c.view.rows)[0] })).toBeNull();
  expect(c.dispatch({ type: 'nextStep', player: 'human' })).toBeNull();
  expect(c.dispatch({ type: 'endTurn', player: 'human' })).toBeNull();
}

describe('GameController', () => {
  it('un tour complet : les IA jouent ensuite et c’est de nouveau à l’humain en terraformation', () => {
    const c = make(); playTurn(c);
    expect(c.view.players[c.view.current].id).toBe('human');
    expect(c.view.round).toBe(2);
    expect(c.view.phase).toBe('terraform');
    expect(c.view.tiles.length).toBeGreaterThan(3); // la pose de l'humain + celle de l'IA
  });
  it('une action refusée renvoie un message et ne change rien', () => {
    const c = make(); const before = JSON.stringify(c.view);
    expect(c.dispatch({ type: 'recruit', player: 'human', count: 99 })).toMatch(/\S/);
    expect(JSON.stringify(c.view)).toBe(before);
  });
  it('la vue ne contient ni le coffre de l’IA ni le contenu des piles', () => {
    const c = make(2); playTurn(c);
    for (const p of c.view.players.filter((x) => x.id !== 'human')) expect('vault' in p).toBe(false);
    expect('piles' in c.view).toBe(false);
  });
  it('les échéances de chrono enchaînent les étapes puis les IA', () => {
    const c = make();
    c.dispatch({ type: 'timeout', player: 'human' }); expect(c.view.phase).toBe('recruit');
    c.dispatch({ type: 'timeout', player: 'human' }); expect(c.view.phase).toBe('conquest');
    c.dispatch({ type: 'timeout', player: 'human' });
    expect(c.view.round).toBe(2);
    expect(c.view.players[c.view.current].id).toBe('human');
  });
  it('la partie finit après 12 tours', () => {
    const c = make(3);
    for (let i = 0; i < 60 && !c.view.finished; i++) c.dispatch({ type: 'timeout', player: 'human' });
    expect(c.view.finished).toBe(true);
  });
  it('une offre à l’IA est traitée sans erreur', () => {
    const c = make();
    const err = c.dispatch({ type: 'proposeTrade', player: 'human', to: 'ai0', give: { wood: 1 }, get: { wheat: 1 } });
    expect(typeof err === 'string' || err === null).toBe(true);
    expect(c.view.pendingTrade).toBeNull();
  });
});
