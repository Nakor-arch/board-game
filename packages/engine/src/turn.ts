import { hexKey } from './board';
import { addBag, produceFor } from './economy';
import { currentPlayer } from './ctx';
import type { Handler } from './ctx';
import { PEOPLE_IDS } from './peoples';
import { visibleKeys } from './vision';
import type { GameState, Hex, PeopleId } from './types';

export const endTurn: Handler<unknown> = (s: GameState) => {
  s.pendingTrade = null;
  s.current += 1;
  if (s.current >= s.players.length) {
    s.current = 0;
    s.round += 1;
  }
  if (s.round > s.maxRounds) {
    s.round = s.maxRounds;
    s.finished = true;
    s.log.push('Fin de la partie');
    return null;
  }
  const p = currentPlayer(s);
  p.usedDeclineThisTurn = false;
  p.jumpUsed = false;
  p.reserve = addBag(p.reserve, produceFor(s, p.id));
  return null;
};

export const decline: Handler<{ newPeople: PeopleId; startHex: Hex }> = (s, a) => {
  const p = currentPlayer(s);
  if (p.usedDeclineThisTurn) return 'Un seul déclin par tour';
  if (!PEOPLE_IDS.includes(a.newPeople)) return 'Peuple inconnu';
  if (a.newPeople === p.peopleId || s.players.some((x) => x.id !== p.id && x.peopleId === a.newPeople)) return 'Ce peuple est déjà pris';
  const start = s.tiles.find((t) => hexKey(t.hex) === hexKey(a.startHex));
  if (!start || !visibleKeys(s, p.id).has(hexKey(start.hex))) return 'Choisissez une case visible';
  if (start.owner) return 'La case de départ doit être neutre';
  for (const t of s.tiles) if (t.owner === p.id) { t.declined = true; t.troops = 1; }
  p.troopsInReserve = 0;
  p.declinedCount += 1;
  p.usedDeclineThisTurn = true;
  p.peopleId = a.newPeople;
  start.owner = p.id; start.troops = 1; start.declined = false;
  s.log.push(`${p.name} met son peuple en déclin`);
  return null;
};
