import { hexKey } from './board';
import { addBag, produceFor } from './economy';
import { currentPlayer } from './ctx';
import type { Handler } from './ctx';
import { PEOPLE_IDS, PEOPLES } from './peoples';
import { drawOffers } from './draft';
import { autoPlace, pilesEmpty } from './terraform';
import type { GameState, Hex, PeopleId } from './types';

/** Début du tour du joueur courant : production, puis terraformation (sautée si les piles sont vides). */
export function startTurn(s: GameState): void {
  const p = currentPlayer(s);
  p.usedDeclineThisTurn = false;
  p.jumpUsed = false;
  s.drawn = null;
  s.phase = pilesEmpty(s) ? 'recruit' : 'terraform';
  p.reserve = addBag(p.reserve, produceFor(s, p.id));
}

export const endTurn: Handler<unknown> = (s: GameState) => {
  if (s.drawn) return "Posez d'abord la case piochée";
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
  startTurn(s);
  return null;
};

/** Passe à l'étape suivante ; depuis la conquête, termine le tour. */
export const nextStep: Handler<unknown> = (s: GameState) => {
  if (s.phase === 'terraform') {
    if (s.drawn) return "Posez d'abord la case piochée";
    if (!pilesEmpty(s)) return 'Piochez une case';
    s.phase = 'recruit';
    return null;
  }
  if (s.phase === 'recruit') { s.phase = 'conquest'; return null; }
  return endTurn(s, undefined);
};

/** Fin du chrono de l'étape : on avance, en posant au hasard une case piochée mais non posée. */
export const timeout: Handler<unknown> = (s: GameState) => {
  if (s.phase === 'draft') return choosePeople(s, { people: s.draft!.offers[0] });
  if (s.phase === 'terraform') {
    if (s.drawn) autoPlace(s);
    s.phase = 'recruit';
    return null;
  }
  if (s.phase === 'recruit') { s.phase = 'conquest'; return null; }
  s.drawn = null;
  return endTurn(s, undefined);
};

export const decline: Handler<{ newPeople: PeopleId; startHex: Hex }> = (s, a) => {
  const p = currentPlayer(s);
  if (p.usedDeclineThisTurn) return 'Un seul déclin par tour';
  if (!PEOPLE_IDS.includes(a.newPeople)) return 'Peuple inconnu';
  if (a.newPeople === p.peopleId || s.players.some((x) => x.id !== p.id && x.peopleId === a.newPeople)) return 'Ce peuple est déjà pris';
  const start = s.tiles.find((t) => hexKey(t.hex) === hexKey(a.startHex));
  if (!start || start.owner) return 'La case de départ doit être une case neutre du plateau';
  for (const t of s.tiles) if (t.owner === p.id) { t.declined = true; t.troops = 1; }
  p.troopsInReserve = 0;
  p.declinedCount += 1;
  p.usedDeclineThisTurn = true;
  p.peopleId = a.newPeople;
  start.owner = p.id; start.troops = 1; start.declined = false;
  s.log.push(`${p.name} met son peuple en déclin`);
  return null;
};

/** Choix du peuple en début de partie : parmi 3 propositions tirées au hasard, jamais un peuple déjà pris. */
export const choosePeople: Handler<{ people: PeopleId }> = (s, a) => {
  const d = s.draft;
  if (!d) return 'Aucun choix de peuple en cours';
  if (!d.offers.includes(a.people)) return 'Ce peuple ne vous est pas proposé';
  const p = currentPlayer(s);
  p.peopleId = a.people;
  d.taken.push(a.people);
  s.log.push(`${p.name} choisit les ${PEOPLES[a.people].name}`);
  s.current += 1;
  if (s.current >= s.players.length) {
    s.current = 0;
    s.draft = null;
    startTurn(s);
    return null;
  }
  const next = drawOffers(s.rng, d.taken);
  s.rng = next.rng;
  d.offers = next.offers;
  return null;
};
