import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/index';
import type { GameState, Target } from '../src/index';
import { mk, mkState } from './helpers';

function fight(n = 3): GameState {
  const s = mkState(n); s.phase = 'combat';
  return s;
}
const atk = (s: GameState, attacker: number, target: Target) => applyAction(s, { type: 'attack', player: 'p0', attacker, target });

describe('combat', () => {
  it('serviteur contre serviteur : riposte et morts retirées', () => {
    const s = fight();
    s.players[0].board = [mk(1, 'soldat')]; s.players[1].board = [mk(2, 'recrue'), mk(3, 'colosse')];
    let r = atk(s, 1, { kind: 'minion', uid: 2 });
    expect(r.ok && r.state.players[1].board.map((m) => m.uid)).toEqual([3]);
    expect(r.ok && r.state.players[0].board[0].health).toBe(2);
    r = atk(s, 1, { kind: 'minion', uid: 3 });
    expect(r.ok && r.state.players[0].board).toHaveLength(0);
  });
  it('contre un héros : pas de riposte, l’armure absorbe d’abord', () => {
    const s = fight(); s.players[0].board = [mk(1, 'soldat')]; s.players[1].armor = 2; s.players[1].board = [];
    const r = atk(s, 1, { kind: 'hero', player: 'p1' });
    expect(r.ok && r.state.players[1].armor).toBe(0);
    expect(r.ok && r.state.players[1].hp).toBe(29);
    expect(r.ok && r.state.players[0].board[0].health).toBe(3);
  });
  it('Provocation : protège son propriétaire seulement', () => {
    const s = fight(); s.players[0].board = [mk(1)];
    s.players[1].board = [mk(2, 'sentinelle'), mk(3, 'recrue')];
    expect(atk(s, 1, { kind: 'hero', player: 'p1' }).ok).toBe(false);
    expect(atk(s, 1, { kind: 'minion', uid: 3 }).ok).toBe(false);
    expect(atk(s, 1, { kind: 'minion', uid: 2 }).ok).toBe(true);
    expect(atk(s, 1, { kind: 'hero', player: 'p2' }).ok).toBe(true);
  });
  it('refus : épuisé, déjà attaqué, propres unités, éliminé, attaque nulle', () => {
    const s = fight(); s.players[0].board = [mk(1, 'soldat', { exhausted: true }), mk(2, 'soldat', { attacked: true }), mk(3, 'soldat', { attack: 0 }), mk(4)];
    s.players[1].board = [];
    for (const u of [1, 2, 3]) expect(atk(s, u, { kind: 'hero', player: 'p1' }).ok).toBe(false);
    expect(atk(s, 4, { kind: 'hero', player: 'p0' }).ok).toBe(false);
    s.players[2].alive = false;
    expect(atk(s, 4, { kind: 'hero', player: 'p2' }).ok).toBe(false);
    expect(atk(s, 99, { kind: 'hero', player: 'p1' }).ok).toBe(false);
    s.phase = 'play';
    expect(atk(s, 4, { kind: 'hero', player: 'p1' }).ok).toBe(false);
  });
  it('héros à 0 : éliminé, à 3 joueurs la partie continue', () => {
    const s = fight(3); s.players[0].board = [mk(1, 'geant')]; s.players[1].hp = 5; s.players[1].board = []; s.players[1].hand = ['soldat'];
    const r = atk(s, 1, { kind: 'hero', player: 'p1' });
    expect(r.ok && r.state.players[1].alive).toBe(false);
    expect(r.ok && r.state.players[1].hand).toEqual([]);
    expect(r.ok && r.state.finished).toBe(false);
  });
  it('à 2 joueurs, élimination = victoire', () => {
    const s = fight(2); s.players[0].board = [mk(1, 'geant')]; s.players[1].hp = 3; s.players[1].board = [];
    const r = atk(s, 1, { kind: 'hero', player: 'p1' });
    expect(r.ok && r.state.finished && r.state.winner).toBe('p0');
    if (r.ok) expect(applyAction(r.state, { type: 'nextStep', player: 'p0' }).ok).toBe(false);
  });
  it('n’altère pas l’état d’entrée', () => {
    const s = fight(); s.players[0].board = [mk(1)]; s.players[1].board = [];
    const before = structuredClone(s);
    atk(s, 1, { kind: 'hero', player: 'p1' });
    expect(s).toEqual(before);
  });
});
