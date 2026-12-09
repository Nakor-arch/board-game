import { PEOPLES, PEOPLE_IDS, RESOURCES, computeScores, winnerOf } from '@boardgame/engine';
import type { Action, GameView, Hex, PeopleId, Resource } from '@boardgame/engine';
import { PLAYER_COLORS, renderBoard } from './boardView';
import { h } from './dom';
import { RESOURCE_LABELS, tradePanel } from './trade';

export type UI = {
  selected: Hex | null;
  error: string;
  notices: string[];
  secondsLeft: number;
  onSelect: (h: Hex | null) => void;
  onAction: (a: Action) => void;
  onReplay: () => void;
};

const bagText = (bag: Record<Resource, number>) => RESOURCES.map((r) => `${RESOURCE_LABELS[r]} ${bag[r]}`).join(' · ');

export function renderGame(root: HTMLElement, view: GameView, ui: UI, winnerState?: { scores: ReturnType<typeof computeScores>; winner: string }): void {
  root.replaceChildren();
  const me = view.players.find((p) => p.id === view.me)!;
  const myTurn = !view.finished && view.players[view.current].id === me.id;
  const act = (a: Action extends infer T ? Omit<Extract<Action, { player: string }>, 'player'> & { type: string } : never) =>
    ui.onAction({ ...(a as object), player: me.id } as Action);

  // Plateau
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  renderBoard(svg, view, (hex) => ui.onSelect(hex), ui.selected);
  const boardWrap = h('div', { class: 'board-wrap' });
  boardWrap.appendChild(svg);

  // Bandeau
  const current = view.players[view.current];
  const top = h('div', { class: 'card top' },
    h('div', {}, h('b', {}, `Tour ${view.round}/${view.maxRounds}`), ' · ', view.finished ? 'Partie terminée' : (myTurn ? 'À vous de jouer' : `Tour de ${current.name}`)),
    h('div', { class: 'timer' + (ui.secondsLeft <= 5 ? ' low' : ''), id: 'timer' }, myTurn ? `${ui.secondsLeft} s` : '—'));

  // Mon peuple et mes ressources
  const people = PEOPLES[me.peopleId];
  const vaultTotal = RESOURCES.reduce((n, r) => n + (me.vault?.[r] ?? 0), 0);
  const resRows = RESOURCES.map((r) => h('tr', {},
    h('td', {}, RESOURCE_LABELS[r]),
    h('td', {}, String(me.reserve[r])),
    h('td', {}, String(me.vault?.[r] ?? 0)),
    h('td', {},
      h('button', { disabled: !myTurn, title: 'Vers le coffre', onclick: () => act({ type: 'moveResources', resource: r, amount: 1 } as never) }, '→'),
      h('button', { disabled: !myTurn, title: 'Hors du coffre', onclick: () => act({ type: 'moveResources', resource: r, amount: -1 } as never) }, '←'))));
  const mine = h('div', { class: 'card' },
    h('h3', {}, `${me.name} — ${people.name}`), h('div', { class: 'muted' }, people.tagline),
    h('table', { class: 'res' }, h('tr', {}, h('th', {}, ''), h('th', {}, 'Visible'), h('th', {}, `Coffre ${vaultTotal}/6`), h('th', {}, '')), ...resRows),
    h('div', { class: 'row' }, `Troupes en réserve : ${me.troopsInReserve}`),
    h('div', { class: 'row' },
      h('button', { disabled: !myTurn, onclick: () => act({ type: 'recruit', count: 1 } as never) }, 'Recruter 1 troupe'),
      h('button', { class: 'primary', disabled: !myTurn, onclick: () => act({ type: 'endTurn' } as never) }, 'Fin de tour')));

  // Banque
  const giveSel = h('select', { id: 'bank-give' }, ...RESOURCES.map((r) => h('option', { value: r }, RESOURCE_LABELS[r])));
  const getSel = h('select', { id: 'bank-get' }, ...RESOURCES.map((r) => h('option', { value: r }, RESOURCE_LABELS[r])));
  getSel.value = 'iron';
  const bank = h('div', { class: 'card' }, h('h3', {}, `Banque (${people.bankRate} pour 1)`),
    h('div', { class: 'row' }, giveSel, '→', getSel,
      h('button', { disabled: !myTurn, onclick: () => act({ type: 'bankTrade', give: giveSel.value, get: getSel.value } as never) }, 'Échanger')));

  // Case sélectionnée
  const sel = ui.selected && view.tiles.find((t) => t.hex.q === ui.selected!.q && t.hex.r === ui.selected!.r);
  const selCard = h('div', { class: 'card' }, h('h3', {}, 'Case sélectionnée'));
  if (!sel) selCard.append(h('div', { class: 'muted' }, 'Cliquez une case du plateau.'));
  else {
    const owner = view.players.find((p) => p.id === sel.owner);
    selCard.append(h('div', {}, `${sel.terrain}${owner ? ` · ${owner.name} (${sel.troops} troupes)${sel.declined ? ' · déclinée' : ''}` : ' · neutre'}`));
    if (myTurn && sel.owner !== me.id) {
      const troops = h('input', { type: 'number', min: 1, value: Math.max(1, Math.min(me.troopsInReserve, 3)), id: 'sel-troops' });
      const iron = h('input', { type: 'number', min: 0, value: 0, id: 'sel-iron' });
      const troopsRow = h('div', { class: 'row' }, 'Troupes ', troops);
      if (sel.owner) troopsRow.append(' Paires de fer ', iron);
      selCard.append(troopsRow);
      selCard.append(sel.owner
        ? h('button', { onclick: () => act({ type: 'attack', target: sel.hex, troops: Number(troops.value), ironPairs: Number(iron.value) } as never) }, 'Attaquer')
        : h('button', { onclick: () => act({ type: 'expand', to: sel.hex, troops: Number(troops.value) } as never) }, 'Prendre la case'));
    }
  }

  // Déclin
  const free = PEOPLE_IDS.filter((id) => id !== me.peopleId && !view.players.some((p) => p.id !== me.id && p.peopleId === id));
  const newPeople = h('select', { id: 'decline-people' }, ...free.map((id) => h('option', { value: id }, PEOPLES[id].name)));
  const decline = h('div', { class: 'card' }, h('h3', {}, `Déclin (${me.declinedCount} fait)`),
    h('div', { class: 'muted' }, 'Sélectionnez une case neutre sur le plateau, choisissez le nouveau peuple.'),
    h('div', { class: 'row' }, newPeople,
      h('button', { disabled: !myTurn || !sel || !!sel.owner, onclick: () => act({ type: 'decline', newPeople: newPeople.value as PeopleId, startHex: sel!.hex } as never) }, 'Décliner')));

  // Scores
  const tileCount = (id: string) => view.tiles.filter((t) => t.owner === id).length;
  const board = h('div', { class: 'card' }, h('h3', {}, 'Joueurs'),
    ...view.players.map((p, i) => h('div', {}, h('span', { class: 'dot', style: `background:${PLAYER_COLORS[i]}` }), `${p.name} (${PEOPLES[p.peopleId].name}) — ${tileCount(p.id)} cases · ${bagText(p.reserve)} · ${p.troopsInReserve} troupes`)));

  const log = h('div', { class: 'card' }, h('h3', {}, 'Journal'), h('div', { class: 'log' },
    ...ui.notices.slice(-3).reverse().map((l) => h('div', {}, h('b', {}, l))),
    ...view.log.slice(-14).reverse().map((l) => h('div', {}, l))));
  const err = h('div', { class: 'err', id: 'error' }, ui.error);

  const side = h('div', { class: 'side' }, top, mine, err, selCard, bank, tradePanel(view, myTurn, (to, give, get) => act({ type: 'proposeTrade', to, give, get } as never)), decline, board, log);
  if (view.finished && winnerState) {
    const w = view.players.find((p) => p.id === winnerState.winner)!;
    side.prepend(h('div', { class: 'card' }, h('h3', {}, `Victoire de ${w.name} !`),
      ...winnerState.scores.map((s) => h('div', {}, `${view.players.find((p) => p.id === s.playerId)!.name} : ${s.score} points`)),
      h('button', { class: 'primary', onclick: () => ui.onReplay() }, 'Rejouer')));
  }
  root.appendChild(h('div', { class: 'game' }, boardWrap, side));
}
export { winnerOf };
