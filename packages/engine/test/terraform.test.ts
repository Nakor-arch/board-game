import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import type { Action } from '../src/actions';
import { fromOffset, hexKey, neighbors, placementSpots } from '../src/board';
import { newGame } from '../src/game';
import { tileOptions } from '../src/options';
import { viewFor } from '../src/view';
import type { GameState } from '../src/types';

const fresh = (n = 2) => newGame({ seed: 3, players: Array.from({ length: n }, (_, i) => ({ id: 'p' + i, name: 'P' + i, isAI: false })) });
const ok = (s: GameState, a: Action) => {
  const r = applyAction(s, a);
  if (!r.ok) throw new Error(r.error);
  return r.state;
};
const err = (s: GameState, a: Action) => {
  const r = applyAction(s, a);
  return r.ok ? null : r.error;
};
const drawn = (s = fresh()) => ok(s, { type: 'drawTile', player: 'p0', pile: 0 });

describe('départ', () => {
  it('commence en terraformation, plateau réduit aux cases de départ, sans contact', () => {
    const s = fresh();
    expect(s.phase).toBe('terraform');
    expect(s.tiles.length).toBe(2);
    const [a, b] = s.tiles;
    expect(neighbors(a.hex).some((h) => hexKey(h) === hexKey(b.hex))).toBe(false);
    expect(s.piles.map((p) => p.length)).toEqual([8, 8, 8]);
    expect([s.cols, s.rows]).toEqual([10, 10]);
  });
});

describe('piocher', () => {
  it('révèle la case du dessus et réduit la pile', () => {
    const s = fresh(); const top = s.piles[1][0];
    const n = ok(s, { type: 'drawTile', player: 'p0', pile: 1 });
    expect(n.drawn).toBe(top);
    expect(n.piles[1].length).toBe(7);
  });
  it('refuse une deuxième pioche, une pile inconnue ou vide', () => {
    expect(err(drawn(), { type: 'drawTile', player: 'p0', pile: 1 })).toMatch(/Posez/);
    expect(err(fresh(), { type: 'drawTile', player: 'p0', pile: 5 })).toBeTruthy();
    const s = fresh(); s.piles[2] = [];
    expect(err(s, { type: 'drawTile', player: 'p0', pile: 2 })).toMatch(/vide/);
  });
  it('refuse hors de l’étape de terraformation', () => {
    const s = fresh(); s.phase = 'recruit';
    expect(err(s, { type: 'drawTile', player: 'p0', pile: 0 })).toMatch(/terraformation/);
  });
});

describe('poser', () => {
  it('pose sur un emplacement valide : la case existe, l’étape passe au recrutement', () => {
    const s = drawn(); const spot = placementSpots(s.tiles, s.cols, s.rows)[0];
    const n = ok(s, { type: 'placeTile', player: 'p0', to: spot });
    expect(n.tiles.length).toBe(3);
    expect(n.tiles.find((t) => hexKey(t.hex) === hexKey(spot))).toMatchObject({ terrain: s.drawn, owner: null });
    expect(n.drawn).toBeNull();
    expect(n.phase).toBe('recruit');
  });
  it('on peut poser contre la case d’un adversaire', () => {
    const s = drawn(); const theirs = s.tiles[1].hex;
    const spot = placementSpots([{ hex: theirs }], s.cols, s.rows)[0];
    expect(applyAction(s, { type: 'placeTile', player: 'p0', to: spot }).ok).toBe(true);
  });
  it('refuse sans pioche, case occupée, non adjacente ou hors limites', () => {
    expect(err(fresh(), { type: 'placeTile', player: 'p0', to: { q: 1, r: 1 } })).toMatch(/Piochez/);
    const s = drawn();
    for (const to of [s.tiles[0].hex, fromOffset(5, 5), fromOffset(-1, 2), fromOffset(10, 2)]) {
      expect(err(s, { type: 'placeTile', player: 'p0', to })).toBeTruthy();
    }
  });
  it('la case posée neutre peut être prise ensuite', () => {
    let s = drawn(); const mine = s.tiles[0].hex;
    const spot = placementSpots([{ hex: mine }], s.cols, s.rows)[0];
    s = ok(s, { type: 'placeTile', player: 'p0', to: spot });
    s = ok(s, { type: 'nextStep', player: 'p0' });
    s.players[0].troopsInReserve = 4;
    const opt = tileOptions(viewFor(s, 'p0')).find((o) => hexKey(o.hex) === hexKey(spot));
    expect(opt).toMatchObject({ kind: 'take' });
  });
});

describe('étapes', () => {
  it('recrutement et conquête refusés pendant la terraformation', () => {
    const s = fresh(); s.players[0].troopsInReserve = 2;
    expect(err(s, { type: 'recruit', player: 'p0', count: 1 })).toMatch(/recrutement/);
    expect(err(s, { type: 'expand', player: 'p0', to: { q: 0, r: 0 }, troops: 1 })).toMatch(/conquête/);
  });
  it('expansion refusée pendant le recrutement', () => {
    const s = drawn(); s.phase = 'recruit';
    expect(err(s, { type: 'expand', player: 'p0', to: { q: 0, r: 0 }, troops: 1 })).toMatch(/conquête/);
  });
  it('nextStep : refusé sans pioche, puis recrutement → conquête → joueur suivant', () => {
    expect(err(fresh(), { type: 'nextStep', player: 'p0' })).toMatch(/Piochez/);
    let s = fresh(); s.piles = [[], [], []];
    s = ok(s, { type: 'nextStep', player: 'p0' }); expect(s.phase).toBe('recruit');
    s = ok(s, { type: 'nextStep', player: 'p0' }); expect(s.phase).toBe('conquest');
    s = ok(s, { type: 'nextStep', player: 'p0' });
    expect(s.players[s.current].id).toBe('p1');
    expect(s.phase).toBe('recruit'); // piles vides : terraformation sautée
  });
  it('un nouveau tour commence en terraformation quand il reste des cases', () => {
    let s = fresh(); s.phase = 'conquest';
    s = ok(s, { type: 'endTurn', player: 'p0' });
    expect(s.phase).toBe('terraform');
  });
  it('endTurn refusé tant qu’une case piochée n’est pas posée', () => {
    expect(err(drawn(), { type: 'endTurn', player: 'p0' })).toMatch(/Posez/);
  });
});

describe('chrono de 10 s par étape', () => {
  it('terraformation sans pioche : étape sautée', () => {
    const n = ok(fresh(), { type: 'timeout', player: 'p0' });
    expect(n.phase).toBe('recruit'); expect(n.tiles.length).toBe(2);
  });
  it('case piochée non posée : posée au hasard, sans la perdre', () => {
    const n = ok(drawn(), { type: 'timeout', player: 'p0' });
    expect(n.tiles.length).toBe(3); expect(n.drawn).toBeNull(); expect(n.phase).toBe('recruit');
    const placed = n.tiles[2];
    expect(placementSpots(n.tiles.slice(0, 2), n.cols, n.rows).some((h) => hexKey(h) === hexKey(placed.hex))).toBe(true);
  });
  it('recrutement → conquête, puis conquête → fin de tour', () => {
    let s = fresh(); s.phase = 'recruit';
    s = ok(s, { type: 'timeout', player: 'p0' }); expect(s.phase).toBe('conquest');
    s = ok(s, { type: 'timeout', player: 'p0' });
    expect(s.players[s.current].id).toBe('p1'); expect(s.phase).toBe('terraform');
  });
  it('annule une offre en attente à la fin du tour', () => {
    const s = fresh(); s.phase = 'conquest';
    s.pendingTrade = { from: 'p0', to: 'p1', give: { wood: 1 }, get: {} };
    expect(ok(s, { type: 'timeout', player: 'p0' }).pendingTrade).toBeNull();
  });
  it('une partie jouée uniquement avec des échéances de chrono va au bout', () => {
    let s = fresh(3);
    for (let i = 0; i < 12 * 3 * 4 && !s.finished; i++) s = ok(s, { type: 'timeout', player: s.players[s.current].id });
    expect(s.finished).toBe(true);
    expect(s.tiles.length).toBe(3); // personne n'a pioché : seules les cases de départ existent
  });
});

describe('vue', () => {
  it('montre le plateau en entier et la taille des piles, pas leur contenu', () => {
    const s = fresh(); const v = viewFor(s, 'p0');
    expect(v.pileSizes).toEqual([8, 8, 8]);
    expect('piles' in v).toBe(false);
    expect('rng' in v).toBe(false);
    expect(v.tiles.length).toBe(2);
  });
});
