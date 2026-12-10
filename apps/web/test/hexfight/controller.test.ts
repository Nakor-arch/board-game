import { describe, it, expect, vi } from 'vitest';
import { HexFightController, createGame } from '../../src/games/hexfight/controller';

const cfg = (n: 1 | 2 | 3) => ({ name: 'Moi', aiCount: n, seed: 7 });
const started = (n: 1 | 2 | 3 = 1) => { const c = new HexFightController(createGame(cfg(n)), 'human'); c.start(); return c; };

describe('HexFightController', () => {
  it('createGame : joueurs et draft', () => {
    const s = createGame(cfg(3));
    expect(s.players.map((p) => p.id)).toEqual(['human', 'ai0', 'ai1', 'ai2']);
    expect(s.phase).toBe('draft');
  });
  it('draft puis début au tour de l’humain', () => {
    const c = started(2);
    expect(c.view.draft!.offers).toHaveLength(3);
    expect(c.dispatch({ type: 'choosePeople', player: 'human', peopleId: c.view.draft!.offers[0] })).toBeNull();
    expect(c.view.phase).toBe('play');
    expect(c.view.players[c.view.current].id).toBe('human');
    expect(new Set(c.view.players.map((p) => p.peopleId)).size).toBe(3);
  });
  it('action refusée : message, état inchangé, aucune notification', () => {
    const c = started();
    const fn = vi.fn(); c.subscribe(fn);
    const before = JSON.stringify(c.state);
    expect(c.dispatch({ type: 'nextStep', player: 'human' })).toMatch(/peuple/);
    expect(JSON.stringify(c.state)).toBe(before);
    expect(fn).not.toHaveBeenCalled();
  });
  it('une notification par dispatch réussi ; les IA jouent puis rendent la main', () => {
    const c = started();
    c.dispatch({ type: 'choosePeople', player: 'human', peopleId: c.view.draft!.offers[0] });
    const fn = vi.fn(); c.subscribe(fn);
    c.dispatch({ type: 'nextStep', player: 'human' });
    expect(c.view.phase).toBe('combat');
    c.dispatch({ type: 'nextStep', player: 'human' });
    expect(fn).toHaveBeenCalledTimes(2);
    expect(c.view.finished || c.view.players[c.view.current].id === 'human').toBe(true);
  });
  it('partie entière en passant les étapes : se termine', () => {
    const c = started(2);
    c.dispatch({ type: 'choosePeople', player: 'human', peopleId: c.view.draft!.offers[0] });
    for (let i = 0; i < 2000 && !c.state.finished; i++) {
      const me = c.state.players[c.state.current];
      if (me.id !== 'human') throw new Error('tour de l’humain attendu');
      c.dispatch({ type: 'nextStep', player: 'human' });
    }
    expect(c.state.finished).toBe(true);
  });
});
