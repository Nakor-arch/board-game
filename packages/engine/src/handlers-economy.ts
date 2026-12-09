import { hexKey, neighbors } from './board';
import { bagTotal } from './economy';
import { PEOPLES } from './peoples';
import { RESOURCES, VAULT_CAPACITY } from './types';
import type { Bag, Resource } from './types';
import { canAfford, currentPlayer, gain, playerById, spend } from './ctx';
import type { Handler } from './ctx';

const isResource = (r: unknown): r is Resource => RESOURCES.includes(r as Resource);
const validBag = (b: Partial<Bag>): boolean =>
  Object.entries(b).every(([k, v]) => isResource(k) && Number.isInteger(v) && (v as number) >= 0);

export const moveResources: Handler<{ resource: Resource; amount: number }> = (s, a) => {
  const p = currentPlayer(s);
  if (!isResource(a.resource)) return 'Ressource inconnue';
  if (!Number.isInteger(a.amount) || a.amount === 0) return 'Quantité invalide';
  if (a.amount > 0) {
    if (p.reserve[a.resource] < a.amount) return 'Pas assez de ressources visibles';
    if (bagTotal(p.vault) + a.amount > VAULT_CAPACITY) return `Le coffre contient ${VAULT_CAPACITY} ressources au maximum`;
    p.reserve[a.resource] -= a.amount; p.vault[a.resource] += a.amount;
  } else {
    if (p.vault[a.resource] < -a.amount) return 'Pas assez de ressources dans le coffre';
    p.vault[a.resource] += a.amount; p.reserve[a.resource] -= a.amount;
  }
  return null;
};

export const recruit: Handler<{ count: number }> = (s, a) => {
  const p = currentPlayer(s);
  if (!Number.isInteger(a.count) || a.count < 1) return 'Nombre de troupes invalide';
  const unit = PEOPLES[p.peopleId].recruitCost;
  const cost = {} as Bag;
  for (const r of RESOURCES) cost[r] = unit[r] * a.count;
  if (!canAfford(p, cost)) return 'Ressources insuffisantes';
  spend(p, cost);
  p.troopsInReserve += a.count;
  s.log.push(`${p.name} recrute ${a.count} troupe(s)`);
  return null;
};

export const bankTrade: Handler<{ give: Resource; get: Resource }> = (s, a) => {
  const p = currentPlayer(s);
  if (!isResource(a.give) || !isResource(a.get)) return 'Ressource inconnue';
  if (a.give === a.get) return 'Choisissez deux ressources différentes';
  const rate = PEOPLES[p.peopleId].bankRate;
  if (!canAfford(p, { [a.give]: rate })) return `Il faut ${rate} ${a.give} pour la banque`;
  spend(p, { [a.give]: rate });
  p.reserve[a.get] += 1;
  s.log.push(`${p.name} échange avec la banque`);
  return null;
};

const areNeighbors = (s: import('./types').GameState, a: string, b: string): boolean => {
  const mine = new Set(s.tiles.filter((t) => t.owner === a).map((t) => hexKey(t.hex)));
  return s.tiles.some((t) => t.owner === b && neighbors(t.hex).some((n) => mine.has(hexKey(n))));
};

export const proposeTrade: Handler<{ to: string; give: Partial<Bag>; get: Partial<Bag> }> = (s, a) => {
  const p = currentPlayer(s);
  const other = playerById(s, a.to);
  if (!other || other.id === p.id) return 'Destinataire invalide';
  if (!areNeighbors(s, p.id, other.id)) return 'Vous devez être voisins pour échanger';
  if (bagTotal(a.give) < 1 && bagTotal(a.get) < 1) return 'Offre vide';
  if (!validBag(a.give) || !validBag(a.get)) return 'Quantité ou ressource invalide';
  if (!canAfford(p, a.give)) return 'Vous ne possédez pas ce que vous offrez';
  s.pendingTrade = { from: p.id, to: other.id, give: { ...a.give }, get: { ...a.get } };
  return null;
};

export const respondTrade: Handler<{ player: string; accept: boolean; bonusResource?: Resource }> = (s, a) => {
  const offer = s.pendingTrade;
  if (!offer) return 'Aucune offre en attente';
  if (offer.to !== a.player) return 'Cette offre ne vous est pas destinée';
  if (!a.accept) { s.pendingTrade = null; return null; }
  if (a.bonusResource !== undefined && !isResource(a.bonusResource)) return 'Ressource bonus inconnue';
  const from = playerById(s, offer.from)!;
  const to = playerById(s, offer.to)!;
  if (!canAfford(to, offer.get)) return 'Vous ne pouvez pas payer cette offre';
  if (!canAfford(from, offer.give)) return "L'offre n'est plus valable";
  spend(from, offer.give); spend(to, offer.get);
  gain(to, offer.give); gain(from, offer.get);
  const bonus = a.bonusResource;
  if (bonus) for (const side of [from, to]) if (PEOPLES[side.peopleId].tradeBonus) side.reserve[bonus] += 1;
  s.pendingTrade = null;
  s.log.push(`${from.name} et ${to.name} concluent un échange`);
  return null;
};
