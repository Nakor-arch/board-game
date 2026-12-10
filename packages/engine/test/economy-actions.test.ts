import { describe, it, expect } from 'vitest';
import { applyAction } from '../src/actions';
import { bagTotal } from '../src/economy';
import { emptyBag, VAULT_CAPACITY } from '../src/types';
import type { GameState } from '../src/types';
import { mkGame, tileAt } from './helpers';

const ok = (s: GameState, a: Parameters<typeof applyAction>[1]) => {
  const r = applyAction(s, a);
  if (!r.ok) throw new Error(r.error);
  return r.state;
};
const bag = (o: Partial<ReturnType<typeof emptyBag>>) => ({ ...emptyBag(), ...o });

function game() {
  const s = mkGame(2);
  s.players[0].peopleId = 'marchands'; s.players[1].peopleId = 'sylvains';
  s.players[0].reserve = bag({ wood: 5, wheat: 5 });
  s.players[1].reserve = bag({ wood: 2, wheat: 2 });
  return s;
}

describe('coffre-fort', () => {
  it('déplace vers le coffre et revient', () => {
    let s = ok(game(), { type: 'moveResources', player: 'p0', resource: 'wood', amount: 3 });
    expect(s.players[0].vault.wood).toBe(3);
    expect(s.players[0].reserve.wood).toBe(2);
    s = ok(s, { type: 'moveResources', player: 'p0', resource: 'wood', amount: -2 });
    expect(s.players[0].vault.wood).toBe(1);
  });
  it('refuse au-delà de la capacité', () => {
    const s = game();
    s.players[0].reserve = bag({ wood: 10 });
    expect(applyAction(s, { type: 'moveResources', player: 'p0', resource: 'wood', amount: VAULT_CAPACITY + 1 }).ok).toBe(false);
  });
  it('refuse si la source est insuffisante', () => {
    expect(applyAction(game(), { type: 'moveResources', player: 'p0', resource: 'iron', amount: 1 }).ok).toBe(false);
    expect(applyAction(game(), { type: 'moveResources', player: 'p0', resource: 'wood', amount: -1 }).ok).toBe(false);
  });
});

describe('recrutement et banque', () => {
  const gameR = () => { const s = game(); s.phase = 'recruit'; return s; };
  it.each([
    ['marchands', bag({ wood: 5, wheat: 5 }), bag({ wood: 4, wheat: 4 })],
    ['fermiers', bag({ wood: 5, wheat: 5 }), bag({ wood: 5, wheat: 4 })],
    ['orques', bag({ wood: 5, wheat: 5 }), bag({ wood: 4, wheat: 3 })],
    ['nains', bag({ wood: 5, wheat: 5, iron: 2 }), bag({ wood: 4, wheat: 4, iron: 1 })],
  ] as const)('%s recrute 1 troupe', (people, start, expected) => {
    const s = gameR(); s.players[0].peopleId = people; s.players[0].reserve = { ...start };
    const n = ok(s, { type: 'recruit', player: 'p0', count: 1 });
    expect(n.players[0].reserve).toEqual(expected);
    expect(n.players[0].troopsInReserve).toBe(1);
  });
  it('refuse sans ressources', () => {
    const s = gameR(); s.players[0].reserve = emptyBag();
    expect(applyAction(s, { type: 'recruit', player: 'p0', count: 1 }).ok).toBe(false);
  });
  it('utilise le coffre pour dépenser', () => {
    const s = gameR(); s.players[0].reserve = bag({ wood: 0, wheat: 0 }); s.players[0].vault = bag({ wood: 1, wheat: 1 });
    const n = ok(s, { type: 'recruit', player: 'p0', count: 1 });
    expect(bagTotal(n.players[0].vault)).toBe(0);
  });
  it.each([['marchands', 2], ['sylvains', 4], ['orques', 5]] as const)('banque %s : %i pour 1', (people, rate) => {
    const s = game(); s.players[0].peopleId = people; s.players[0].reserve = bag({ wood: rate });
    const n = ok(s, { type: 'bankTrade', player: 'p0', give: 'wood', get: 'iron' });
    expect(n.players[0].reserve).toEqual(bag({ iron: 1 }));
    s.players[0].reserve = bag({ wood: rate - 1 });
    expect(applyAction(s, { type: 'bankTrade', player: 'p0', give: 'wood', get: 'iron' }).ok).toBe(false);
  });
});

describe('échanges entre joueurs', () => {
  function neighborsGame() {
    const s = game();
    for (const t of s.tiles) { t.owner = null; t.troops = 0; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 0, 0).troops = 1;
    tileAt(s, 1, 0).owner = 'p1'; tileAt(s, 1, 0).troops = 1;
    return s;
  }
  const offer = { type: 'proposeTrade', player: 'p0', to: 'p1', give: { wood: 2 }, get: { wheat: 1 } } as const;
  it('échange atomique accepté', () => {
    let s = ok(neighborsGame(), offer);
    s = ok(s, { type: 'respondTrade', player: 'p1', accept: true });
    expect(s.players[0].reserve.wood).toBe(3); expect(s.players[0].reserve.wheat).toBe(6);
    expect(s.players[1].reserve.wood).toBe(4); expect(s.players[1].reserve.wheat).toBe(1);
    expect(s.pendingTrade).toBeNull();
  });
  it('Marchands gagnent une ressource au choix', () => {
    let s = ok(neighborsGame(), offer);
    s = ok(s, { type: 'respondTrade', player: 'p1', accept: true, bonusResource: 'iron' });
    expect(s.players[0].reserve.iron).toBe(1);
  });
  it('refuse sans cases voisines', () => {
    const s = neighborsGame(); tileAt(s, 1, 0).owner = null; tileAt(s, 3, 0).owner = 'p1';
    expect(applyAction(s, offer).ok).toBe(false);
  });
  it('refuse si le proposant ne possède pas ce qu’il offre', () => {
    const s = neighborsGame(); s.players[0].reserve = emptyBag();
    expect(applyAction(s, offer).ok).toBe(false);
  });
  it('accepte avec le coffre du proposant', () => {
    const s = neighborsGame(); s.players[0].reserve = emptyBag(); s.players[0].vault = bag({ wood: 2 });
    const n = ok(s, offer);
    expect(ok(n, { type: 'respondTrade', player: 'p1', accept: true }).players[0].vault.wood).toBe(0);
  });
  it('accepter sans pouvoir payer est refusé sans effet', () => {
    const s = ok(neighborsGame(), offer);
    s.players[1].reserve = emptyBag();
    const before = JSON.stringify(s);
    expect(applyAction(s, { type: 'respondTrade', player: 'p1', accept: true }).ok).toBe(false);
    expect(JSON.stringify(s)).toBe(before);
  });
  it('refuser annule l’offre', () => {
    let s = ok(neighborsGame(), offer);
    s = ok(s, { type: 'respondTrade', player: 'p1', accept: false });
    expect(s.pendingTrade).toBeNull();
  });
});

describe('règles générales', () => {
  it('refuse une action hors tour', () => {
    expect(applyAction({ ...game(), phase: 'recruit' }, { type: 'recruit', player: 'p1', count: 1 }).ok).toBe(false);
  });
  it('ne mute jamais l’état', () => {
    const s = game(); const before = JSON.stringify(s);
    applyAction({ ...s, phase: 'recruit' }, { type: 'recruit', player: 'p0', count: 1 });
    expect(JSON.stringify(s)).toBe(before);
  });
});

describe('validation des entrées (revue finale)', () => {
  it('refuse une ressource inconnue partout', () => {
    const s = game();
    for (const a of [
      { type: 'bankTrade', player: 'p0', give: 'gold', get: 'iron' },
      { type: 'bankTrade', player: 'p0', give: 'wood', get: 'gold' },
      { type: 'moveResources', player: 'p0', resource: 'gold', amount: 1 },
    ] as unknown as Parameters<typeof applyAction>[1][]) expect(applyAction(s, a).ok).toBe(false);
  });
  it('refuse un bonusResource inconnu', () => {
    const s = game();
    for (const t of s.tiles) { t.owner = null; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 1, 0).owner = 'p1';
    const n = ok(s, { type: 'proposeTrade', player: 'p0', to: 'p1', give: { wood: 1 }, get: { wheat: 1 } });
    expect(applyAction(n, { type: 'respondTrade', player: 'p1', accept: true, bonusResource: 'gold' as never }).ok).toBe(false);
  });
  it('refuse les quantités non entières ou clés inconnues dans une offre', () => {
    const s = game();
    for (const t of s.tiles) { t.owner = null; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 1, 0).owner = 'p1';
    for (const [give, get] of [[{ wood: 1.5 }, { wheat: 1 }], [{ wood: 1 }, { wheat: 0.5 }], [{ gold: 1 }, { wheat: 1 }]] as const)
      expect(applyAction(s, { type: 'proposeTrade', player: 'p0', to: 'p1', give: give as never, get: get as never }).ok).toBe(false);
  });
  it("l'offre ne partage pas de référence avec l'appelant", () => {
    const s = game();
    for (const t of s.tiles) { t.owner = null; }
    tileAt(s, 0, 0).owner = 'p0'; tileAt(s, 1, 0).owner = 'p1';
    const give = { wood: 1 };
    const n = ok(s, { type: 'proposeTrade', player: 'p0', to: 'p1', give, get: { wheat: 1 } });
    give.wood = 99;
    expect(n.pendingTrade!.give.wood).toBe(1);
  });
});
