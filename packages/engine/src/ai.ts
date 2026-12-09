import { applyAction } from './actions';
import type { Action } from './actions';
import { bagTotal } from './economy';
import { PEOPLES, PEOPLE_IDS } from './peoples';
import { RESOURCES, TERRAIN_DEFENSE, emptyBag } from './types';
import type { GameState, Hex } from './types';
import type { GameView } from './view';

/** Reconstitue un état jouable à partir d'une vue (coffres adverses vides, rng nul) pour tester la légalité. */
function stateFromView(view: GameView): GameState {
  const players = view.players.map((p) => ({ ...p, vault: p.vault ?? emptyBag() }));
  const { me: _me, ...rest } = view;
  void _me;
  return { ...structuredClone(rest), players: structuredClone(players), rng: 0, current: players.findIndex((p) => p.id === view.me) };
}

const legal = (s: GameState, a: Action): boolean => applyAction(s, a).ok;

/** Prochaine action d'une IA, calculée à partir de sa seule vue. L'appelant boucle jusqu'à `endTurn`. */
export function chooseAction(view: GameView): Action {
  const s = stateFromView(view);
  const player = s.players[s.current];
  const me = player.id;
  const people = PEOPLES[player.peopleId];
  const maxTroops = Math.min(player.troopsInReserve, 8);

  // 1. Expansion : la case neutre la plus rentable que l'on peut payer maintenant.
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

  // 2. Attaque : seulement si l'avantage est net (l'égalité profite au défenseur).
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

  // 3. Recrutement.
  if (player.troopsInReserve < 8 && legal(s, { type: 'recruit', player: me, count: 1 })) {
    return { type: 'recruit', player: me, count: 1 };
  }

  // 4. Déclin tardif, pour les points.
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

