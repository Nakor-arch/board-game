import { applyAction } from './actions';
import type { Action } from './actions';
import { bagTotal } from './economy';
import { PEOPLES, PEOPLE_IDS } from './peoples';
import { RESOURCES, TERRAIN_DEFENSE } from './types';
import type { GameState, Hex } from './types';
import { hexDistance, placementSpots } from './board';
import type { GameView } from './view';
import { stateFromView } from './fromView';

const legal = (s: GameState, a: Action): boolean => applyAction(s, a).ok;

/** Case où poser la tuile piochée : collée à notre territoire, au plus près d'un adversaire. */
function bestSpot(s: GameState, me: string): Hex {
  const spots = placementSpots(s.tiles, s.cols, s.rows);
  const mine = s.tiles.filter((t) => t.owner === me);
  const enemies = s.tiles.filter((t) => t.owner && t.owner !== me);
  const touching = spots.filter((h) => mine.some((t) => hexDistance(t.hex, h) === 1));
  const pool = touching.length ? touching : spots;
  const score = (h: Hex) => Math.min(99, ...enemies.map((e) => hexDistance(e.hex, h)));
  return pool.reduce((best, h) => (score(h) < score(best) ? h : best), pool[0]);
}

/** Prochaine action d'une IA, calculée à partir de sa seule vue. L'appelant boucle jusqu'à la fin de son tour. */
export function chooseAction(view: GameView): Action {
  const s = stateFromView(view);
  const player = s.players[s.current];
  const me = player.id;
  const people = PEOPLES[player.peopleId];

  // Avant la partie : choix du peuple.
  if (s.phase === 'draft' && s.draft?.offers.length) return { type: 'choosePeople', player: me, people: s.draft.offers[0] };

  // Étape 1 : terraformation.
  if (s.phase === 'terraform') {
    if (s.drawn) return { type: 'placeTile', player: me, to: bestSpot(s, me) };
    const biggest = s.piles.reduce((best, p, i) => (p.length > s.piles[best].length ? i : best), 0);
    if (s.piles[biggest].length > 0) return { type: 'drawTile', player: me, pile: biggest };
    return { type: 'nextStep', player: me };
  }

  // Étape 2 : recrutement.
  if (s.phase === 'recruit') {
    if (player.troopsInReserve < 8 && legal(s, { type: 'recruit', player: me, count: 1 })) return { type: 'recruit', player: me, count: 1 };
    return { type: 'nextStep', player: me };
  }

  // Étape 3 : conquête.
  const maxTroops = Math.min(player.troopsInReserve, 8);
  let best: { to: Hex; troops: number; score: number } | null = null;
  for (const t of s.tiles) {
    if (t.owner) continue;
    const worth = people.produce[t.terrain] ?? 1;
    for (let n = 1; n <= maxTroops; n++) {
      if (legal(s, { type: 'expand', player: me, to: t.hex, troops: n })) {
        const score = worth * 3 - n;
        if (!best || score > best.score) best = { to: t.hex, troops: n, score };
        break;
      }
    }
  }
  if (best) return { type: 'expand', player: me, to: best.to, troops: best.troops };

  if (maxTroops >= 2) {
    let target: { hex: Hex; margin: number } | null = null;
    for (const t of s.tiles) {
      if (!t.owner || t.owner === me) continue;
      const def = s.players.find((p) => p.id === t.owner)!;
      const dp = PEOPLES[def.peopleId];
      const defBase = t.troops + TERRAIN_DEFENSE[t.terrain] + dp.defenseBonus + (dp.defenseTerrainBonus[t.terrain] ?? 0);
      const margin = maxTroops + people.attackBonus - defBase;
      if (margin >= 1 && legal(s, { type: 'attack', player: me, target: t.hex, troops: maxTroops, ironPairs: 0 }) && (!target || margin > target.margin)) {
        target = { hex: t.hex, margin };
      }
    }
    if (target) return { type: 'attack', player: me, target: target.hex, troops: maxTroops, ironPairs: 0 };
  }

  if (s.round >= 10 && player.declinedCount < 3 && !player.usedDeclineThisTurn) {
    const free = PEOPLE_IDS.find((id) => id !== player.peopleId && !s.players.some((p) => p.peopleId === id));
    const start = s.tiles.find((t) => !t.owner);
    if (free && start) {
      const a: Action = { type: 'decline', player: me, newPeople: free, startHex: start.hex };
      if (legal(s, a)) return a;
    }
  }
  return { type: 'endTurn', player: me };
}

/** Réponse d'une IA à une offre d'échange : accepte si elle reçoit au moins autant qu'elle donne et peut payer. */
export function answerTrade(view: GameView): Action {
  const s = stateFromView(view);
  const offer = s.pendingTrade;
  const me = view.me;
  const refuse: Action = { type: 'respondTrade', player: me, accept: false };
  if (!offer || offer.to !== me) return refuse;
  // Le coffre du proposant nous est caché : on lui suppose de quoi payer et le moteur tranchera.
  const from = s.players.find((p) => p.id === offer.from);
  if (from) for (const r of RESOURCES) from.reserve[r] += offer.give[r] ?? 0;
  const accept: Action = { type: 'respondTrade', player: me, accept: true, bonusResource: 'wheat' };
  const fair = bagTotal(offer.give) >= bagTotal(offer.get);
  return fair && legal(s, accept) ? accept : refuse;
}

