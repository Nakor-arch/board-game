import { PEOPLES, PEOPLE_IDS, RESOURCES, checkAction, hexKey, tileOptions } from '@boardgame/engine';
import type { Action, GameView, Hex, PeopleId, Resource, TileOption } from '@boardgame/engine';
import { PLAYER_COLORS, TERRAIN_LABELS, renderBoard } from './boardView';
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

export type EndInfo = { scores: { playerId: string; score: number; tiles: number }[]; winner: string };

const hexLabel = (hx: Hex) => `(${hx.q},${hx.r})`;

export function renderGame(root: HTMLElement, view: GameView, ui: UI, end?: EndInfo): void {
  root.replaceChildren();
  const me = view.players.find((p) => p.id === view.me)!;
  const myTurn = !view.finished && view.players[view.current].id === me.id;
  const people = PEOPLES[me.peopleId];
  const act = (a: Record<string, unknown>) => ui.onAction({ ...a, player: me.id } as Action);
  const options: TileOption[] = tileOptions(view);

  // Plateau
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  renderBoard(svg, view, (hex) => ui.onSelect(hex), ui.selected, options);
  const boardWrap = h('div', { class: 'board-wrap' });
  boardWrap.appendChild(svg);

  // En-tête : tour, chrono, peuple, ressources
  const current = view.players[view.current];
  const vault = RESOURCES.reduce((n, r) => n + (me.vault?.[r] ?? 0), 0);
  const head = h('div', { class: 'card' },
    h('div', { class: 'top' },
      h('div', {}, h('b', {}, `Tour ${view.round}/${view.maxRounds}`), ' · ', view.finished ? 'Partie terminée' : myTurn ? 'À vous de jouer' : `Tour de ${current.name}`),
      h('div', { class: 'timer' + (ui.secondsLeft <= 5 ? ' low' : ''), id: 'timer' }, myTurn ? `${ui.secondsLeft} s` : '—')),
    h('div', {}, h('b', {}, `${me.name} · ${people.name}`), ` — ${people.tagline}`),
    h('div', {}, RESOURCES.map((r) => `${RESOURCE_LABELS[r]} ${me.reserve[r]}`).join(' · '), ` · Coffre ${vault}/6 · `, h('b', {}, `${me.troopsInReserve} troupe(s)`)));

  // Case sélectionnée
  const sel = ui.selected ? view.tiles.find((t) => hexKey(t.hex) === hexKey(ui.selected!)) : undefined;
  const selOption = sel ? options.find((o) => hexKey(o.hex) === hexKey(sel.hex)) : undefined;
  const selCard = h('div', { class: 'card', id: 'selected-card' }, h('h3', {}, 'Case sélectionnée'));
  if (!sel) selCard.append(h('div', { class: 'muted' }, 'Cliquez une case : en vert vous pouvez la prendre, en rouge l\'attaquer.'));
  else if (sel.known === 'hidden') selCard.append(h('div', { class: 'muted' }, 'Case inconnue : approchez-vous pour la découvrir.'));
  else {
    const owner = view.players.find((p) => p.id === sel.owner);
    selCard.append(h('div', {}, `${sel.terrain ? TERRAIN_LABELS[sel.terrain] : '?'} ${hexLabel(sel.hex)}`,
      sel.known === 'explored' ? ' · déjà vue, occupation inconnue' : owner ? ` · ${owner.name} (${sel.troops} troupes)${sel.declined ? ' · déclinée' : ''}` : ' · neutre'));
    if (selOption) {
      const troops = h('input', { type: 'number', min: 1, step: 1, id: 'sel-troops', value: Math.max(selOption.minTroops, Math.min(me.troopsInReserve, selOption.minTroops + 1)) });
      const iron = h('input', { type: 'number', min: 0, step: 1, id: 'sel-iron', value: 0 });
      const row = h('div', { class: 'row' }, 'Troupes ', troops);
      if (selOption.kind === 'attack') row.append(' Paires de fer ', iron);
      selCard.append(row);
      if (!selOption.affordable) selCard.append(h('div', { class: 'muted' }, `Il vous faut au moins ${selOption.minTroops} troupe(s) en réserve : recrutez d'abord.`));
      selCard.append(selOption.kind === 'attack'
        ? h('button', { class: 'primary', disabled: !selOption.affordable, onclick: () => act({ type: 'attack', target: sel.hex, troops: Number(troops.value), ironPairs: Number(iron.value) }) }, 'Attaquer')
        : h('button', { class: 'primary', disabled: !selOption.affordable, onclick: () => act({ type: 'expand', to: sel.hex, troops: Number(troops.value) }) }, 'Prendre la case'));
    } else if (myTurn && sel.owner !== me.id) selCard.append(h('div', { class: 'muted' }, 'Hors de portée : elle doit toucher votre territoire.'));
  }

  // Actions possibles
  const free = PEOPLE_IDS.filter((id) => id !== me.peopleId && !view.players.some((p) => p.id !== me.id && p.peopleId === id));
  const newPeople = h('select', { id: 'decline-people' }, ...free.map((id) => h('option', { value: id }, PEOPLES[id].name)));
  const item = (label: string, reason: string | null, onclick: () => void, primary = false) =>
    h('div', { class: 'action' }, h('button', { class: primary ? 'primary' : '', disabled: reason !== null, onclick }, label),
      h('span', { class: 'why' }, reason ?? ''));
  const reasonFor = (a: Action): string | null => (myTurn ? checkAction(view, a) : view.finished ? 'Partie terminée' : 'Ce n\'est pas votre tour');
  const declineStart = sel && sel.known === 'visible' && !sel.owner ? sel.hex : { q: 99, r: 99 };
  const declineReason = !myTurn ? reasonFor({ type: 'endTurn', player: me.id })
    : !sel || sel.owner || sel.known !== 'visible' ? 'Sélectionnez d\'abord une case neutre visible'
    : free.length === 0 ? 'Aucun peuple libre'
    : checkAction(view, { type: 'decline', player: me.id, newPeople: free[0], startHex: declineStart });
  const takes = options.filter((o) => o.kind === 'take').length;
  const attacks = options.filter((o) => o.kind === 'attack').length;
  const actions = h('div', { class: 'card' }, h('h3', {}, 'Actions possibles'),
    h('div', { class: 'actions' },
      item('Recruter 1 troupe', reasonFor({ type: 'recruit', player: me.id, count: 1 }), () => act({ type: 'recruit', count: 1 })),
      h('div', { class: 'row' },
        h('span', { class: 'pill take' }, `${takes} case(s) à prendre`),
        h('span', { class: 'pill attack' }, `${attacks} case(s) à attaquer`),
        h('span', { class: 'muted' }, 'en vert / rouge sur le plateau')),
      h('div', { class: 'action' }, h('button', { disabled: declineReason !== null, onclick: () => act({ type: 'decline', newPeople: newPeople.value as PeopleId, startHex: declineStart }) }, 'Décliner mon peuple'),
        h('span', { class: 'why' }, declineReason ?? '', ' ', declineReason === null ? newPeople : '')),
      item('Fin de tour', myTurn ? null : reasonFor({ type: 'endTurn', player: me.id }), () => act({ type: 'endTurn' }), true)));
  if (declineReason !== null && free.length) newPeople.style.display = 'none';

  // Menus repliés
  const vaultRows = RESOURCES.map((r: Resource) => h('tr', {},
    h('td', {}, RESOURCE_LABELS[r]), h('td', {}, String(me.reserve[r])), h('td', {}, String(me.vault?.[r] ?? 0)),
    h('td', {},
      h('button', { disabled: !myTurn, title: 'Vers le coffre', onclick: () => act({ type: 'moveResources', resource: r, amount: 1 }) }, '→'),
      h('button', { disabled: !myTurn, title: 'Hors du coffre', onclick: () => act({ type: 'moveResources', resource: r, amount: -1 }) }, '←'))));
  const coffre = h('details', { class: 'card' }, h('summary', {}, `Coffre-fort (${vault}/6, invisible des adversaires)`),
    h('table', { class: 'res' }, h('tr', {}, h('th', {}, ''), h('th', {}, 'Visible'), h('th', {}, 'Coffre'), h('th', {}, '')), ...vaultRows));

  const giveSel = h('select', { id: 'bank-give' }, ...RESOURCES.map((r) => h('option', { value: r }, RESOURCE_LABELS[r])));
  const getSel = h('select', { id: 'bank-get' }, ...RESOURCES.map((r) => h('option', { value: r }, RESOURCE_LABELS[r])));
  getSel.value = 'iron';
  const bank = h('details', { class: 'card' }, h('summary', {}, `Banque (${people.bankRate} pour 1)`),
    h('div', { class: 'row' }, giveSel, '→', getSel,
      h('button', { disabled: !myTurn, onclick: () => act({ type: 'bankTrade', give: giveSel.value, get: getSel.value }) }, 'Échanger')));

  const trade = h('details', { class: 'card' }, h('summary', {}, 'Échanger avec un voisin'),
    tradePanel(view, myTurn, (to, give, get) => act({ type: 'proposeTrade', to, give, get })));

  const tileCount = (id: string) => view.tiles.filter((t) => t.owner === id).length;
  const players = h('details', { class: 'card' }, h('summary', {}, 'Joueurs'),
    ...view.players.map((p, i) => h('div', {}, h('span', { class: 'dot', style: `background:${PLAYER_COLORS[i]}` }),
      `${p.name} (${PEOPLES[p.peopleId].name}) · ${RESOURCES.map((r) => `${RESOURCE_LABELS[r]} ${p.reserve[r]}`).join(' ')} · ${p.troopsInReserve} troupes`
      + (p.id === me.id ? ` · ${tileCount(p.id)} cases` : ''))));

  const log = h('details', { class: 'card', open: true }, h('summary', {}, 'Journal'),
    h('div', { class: 'log' },
      ...ui.notices.slice(-3).reverse().map((l) => h('div', {}, h('b', {}, l))),
      ...view.log.slice(-14).reverse().map((l) => h('div', {}, l))));

  const side = h('div', { class: 'side' }, head, h('div', { class: 'err', id: 'error' }, ui.error), actions, selCard, coffre, bank, trade, players, log);
  if (view.finished && end) {
    const w = view.players.find((p) => p.id === end.winner)!;
    side.prepend(h('div', { class: 'card' }, h('h3', {}, `Victoire de ${w.name} !`),
      ...end.scores.map((s) => h('div', {}, `${view.players.find((p) => p.id === s.playerId)!.name} : ${s.score} points`)),
      h('button', { class: 'primary', onclick: () => ui.onReplay() }, 'Rejouer')));
  }
  root.appendChild(h('div', { class: 'game' }, boardWrap, side));
}
