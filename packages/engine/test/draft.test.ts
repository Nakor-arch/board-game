import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import type { Action } from '../src/actions';
import { chooseAction } from '../src/ai';
import { newGame } from '../src/game';
import { PEOPLE_IDS } from '../src/peoples';
import { viewFor } from '../src/view';
import type { GameState } from '../src/types';

const mk = (n = 3, seed = 5) => newGame({ seed, draft: true, players: Array.from({ length: n }, (_, i) => ({ id: 'p' + i, name: 'P' + i, isAI: false })) });
const ok = (s: GameState, a: Action) => {
  const r = applyAction(s, a);
  if (!r.ok) throw new Error(r.error);
  return r.state;
};
const err = (s: GameState, a: Action) => { const r = applyAction(s, a); return r.ok ? null : r.error; };
const pick = (s: GameState, i = 0): GameState => ok(s, { type: 'choosePeople', player: s.players[s.current].id, people: s.draft!.offers[i] });

describe('choix du peuple', () => {
  it('commence par le choix du peuple : 3 propositions distinctes, avant toute partie', () => {
    const s = mk();
    expect(s.phase).toBe('draft');
    expect(s.draft!.offers.length).toBe(3);
    expect(new Set(s.draft!.offers).size).toBe(3);
    expect(s.draft!.taken).toEqual([]);
  });
  it('les propositions sont tirées par le moteur, donc reproductibles selon le seed', () => {
    expect(mk(3, 5).draft!.offers).toEqual(mk(3, 5).draft!.offers);
    const seeds = new Set([1, 2, 3, 4, 5, 6, 7, 8].map((x) => mk(3, x).draft!.offers.join()));
    expect(seeds.size).toBeGreaterThan(1);
  });
  it('choisir un peuple proposé l’attribue et passe au joueur suivant avec de nouvelles propositions', () => {
    const s = mk(); const choice = s.draft!.offers[1];
    const n = pick(s, 1);
    expect(n.players[0].peopleId).toBe(choice);
    expect(n.draft!.taken).toEqual([choice]);
    expect(n.current).toBe(1);
    expect(n.draft!.offers).not.toContain(choice);
    expect(n.draft!.offers.length).toBe(3);
  });
  it('refuse un peuple non proposé ou déjà pris', () => {
    const s = mk();
    const notOffered = PEOPLE_IDS.find((p) => !s.draft!.offers.includes(p))!;
    expect(err(s, { type: 'choosePeople', player: 'p0', people: notOffered })).toMatch(/proposé/);
    const n = pick(s);
    expect(n.draft!.offers).not.toContain(n.draft!.taken[0]);
    expect(err(n, { type: 'choosePeople', player: 'p1', people: n.draft!.taken[0] })).toBeTruthy();
  });
  it('refuse de choisir hors de son tour', () => {
    const s = mk();
    expect(err(s, { type: 'choosePeople', player: 'p1', people: s.draft!.offers[0] })).toBeTruthy();
  });
  it('refuse toute autre action pendant le choix', () => {
    const s = mk();
    for (const a of [{ type: 'drawTile', player: 'p0', pile: 0 }, { type: 'endTurn', player: 'p0' }, { type: 'nextStep', player: 'p0' }] as Action[]) {
      expect(err(s, a)).toBeTruthy();
    }
  });
  it.each([2, 3, 4])('à %i joueurs : tous les peuples sont différents et la partie démarre', (n) => {
    let s = mk(n, 11);
    for (let i = 0; i < n; i++) s = pick(s, i % 3);
    expect(new Set(s.players.map((p) => p.peopleId)).size).toBe(n);
    expect(s.phase).toBe('terraform');
    expect(s.draft).toBeNull();
    expect(s.current).toBe(0);
    expect(s.round).toBe(1);
  });
  it('la production du premier tour tient compte du peuple choisi', () => {
    let s = mk(2, 3);
    s.draft!.offers = ['fermiers', 'nains', 'orques'];
    s = ok(s, { type: 'choosePeople', player: 'p0', people: 'fermiers' });
    s = pick(s);
    // une case de départ en plaine : les Fermiers font ×2 en blé (2 de départ + 2)
    expect(s.players[0].reserve.wheat).toBe(4);
  });
  it('en cas d’échéance de chrono, le premier peuple proposé est attribué', () => {
    const s = mk(); const first = s.draft!.offers[0];
    expect(ok(s, { type: 'timeout', player: 'p0' }).players[0].peopleId).toBe(first);
  });
  it('la vue ne montre les propositions qu’à celui qui choisit', () => {
    const s = mk();
    expect(viewFor(s, 'p0').draft!.offers).toEqual(s.draft!.offers);
    expect(viewFor(s, 'p1').draft!.offers).toEqual([]);
  });
  it('l’IA choisit un des peuples proposés', () => {
    const s = mk();
    const a = chooseAction(viewFor(s, 'p0'));
    expect(a).toMatchObject({ type: 'choosePeople', player: 'p0' });
    expect(s.draft!.offers).toContain((a as { people: string }).people);
  });
  it('une partie complète avec choix de peuple par des IA va au bout', () => {
    let s = mk(3, 9); let guard = 0;
    while (!s.finished && guard++ < 5000) {
      const id = s.players[s.current].id;
      s = ok(s, chooseAction(viewFor(s, id)));
    }
    expect(s.finished).toBe(true);
    expect(new Set(s.players.map((p) => p.peopleId)).size).toBe(3);
  });
});
