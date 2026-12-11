import { CARDS, HERO_POWERS, HERO_POWER_COST, PEOPLE_DECKS } from '@boardgame/hexfight';
import type { Action, GameView, PlayerView, Target } from '@boardgame/hexfight';
import { PEOPLE_IDENTITY } from '@boardgame/shared';
import type { PeopleId } from '@boardgame/shared';
import { h } from '../../dom';
import { analyzeCard, analyzeHeroPower, attackOptions, isMyTurn, readyAttackers } from '@boardgame/hexfight';
import { artEl, peopleArtUrl, PEOPLE_GLYPH } from './art';
import type { FX } from './playback';
import { sectorsFor } from './tableLayout';
import { ambientEl } from './ambient';
import { backEl, cardEl, castEl, minionEl } from './views';

export type Mode =
  | { kind: 'idle' }
  | { kind: 'cardTarget'; handIndex: number; targets: Target[] }
  | { kind: 'powerTarget'; targets: Target[] }
  | { kind: 'powerDiscard'; indexes: number[] }
  | { kind: 'attack'; uid: number; targets: Target[] };

export type UI = {
  mode: Mode;
  error: string;
  secondsLeft: number;
  onAction(a: Action): void;
  onMode(m: Mode): void;
  onBlocked(reason: string): void;
  onReplay(): void;
  locked?: boolean;
};

/** Délai de survol avant l'affichage de l'infobulle du pouvoir. */
export const TIP_DELAY_MS = 1000;

const sameTarget = (a: Target, b: Target) => (a.kind === 'hero' ? b.kind === 'hero' && a.player === b.player : b.kind === 'minion' && a.uid === b.uid);
const modeTargets = (m: Mode): Target[] => (m.kind === 'cardTarget' || m.kind === 'powerTarget' || m.kind === 'attack' ? m.targets : []);

function renderDraft(root: HTMLElement, view: GameView, ui: UI): void {
  const offers = view.draft?.offers ?? [];
  root.replaceChildren(h('section', { class: 'card hf-draft' },
    h('h2', {}, 'Choisissez votre peuple'),
    offers.length === 0 ? h('p', { class: 'muted' }, 'En attente des autres joueurs…') : h('div', { class: 'hf-choices' },
      ...offers.map((id: PeopleId) => {
        const p = PEOPLE_IDENTITY[id];
        const power = HERO_POWERS[id];
        const own = PEOPLE_DECKS[id].filter((c) => CARDS[c].peopleId === id);
        return h('button', {
          class: 'hf-choice', id: `choose-${id}`, style: `border-color:${p.color}`,
          onclick: () => ui.onAction({ type: 'choosePeople', player: view.me, peopleId: id }),
        },
        h('b', { style: `color:${p.color}` }, p.name),
        h('small', {}, p.theme),
        h('span', {}, `Pouvoir : ${power.name} — ${power.description}`),
        h('span', { class: 'muted' }, `Cartes : ${own.map((c) => CARDS[c].name).join(', ')}`));
      }))));
}

export function renderGame(root: HTMLElement, view: GameView, ui: UI, fx: FX = {}): void {
  if (view.phase === 'draft') { renderDraft(root, view, ui); return; }
  const me = view.players.find((p) => p.id === view.me)!;
  const myTurn = isMyTurn(view);
  const targets = modeTargets(ui.mode);
  const isTarget = (t: Target) => targets.some((x) => sameTarget(x, t));
  const ready = ui.mode.kind === 'attack' || view.phase === 'combat' ? readyAttackers(view) : [];

  const resolve = (t: Target): void => {
    const m = ui.mode;
    if (m.kind === 'cardTarget') ui.onAction({ type: 'playCard', player: view.me, handIndex: m.handIndex, target: t });
    else if (m.kind === 'powerTarget') ui.onAction({ type: 'heroPower', player: view.me, target: t });
    else if (m.kind === 'attack') ui.onAction({ type: 'attack', player: view.me, attacker: m.uid, target: t });
  };
  const onHero = (p: PlayerView) => { const t: Target = { kind: 'hero', player: p.id }; if (isTarget(t)) resolve(t); };
  const onMinion = (p: PlayerView, uid: number) => {
    const t: Target = { kind: 'minion', uid };
    if (isTarget(t)) { resolve(t); return; }
    if (ui.mode.kind === 'attack' && ui.mode.uid === uid) { ui.onMode({ kind: 'idle' }); return; }
    if (p.id === view.me && ready.includes(uid)) ui.onMode({ kind: 'attack', uid, targets: attackOptions(view, uid) });
  };

  const heroEl = (p: PlayerView): HTMLElement => {
    const id = PEOPLE_IDENTITY[p.peopleId];
    return h('div', {
      class: `hf-hero ${isTarget({ kind: 'hero', player: p.id }) ? 'target' : ''}`, 'data-player': p.id, role: 'button', tabindex: 0,
      onclick: () => onHero(p),
    },
    artEl(peopleArtUrl(p.peopleId), { color: id.color, glyph: PEOPLE_GLYPH[p.peopleId], cls: 'round' }),
    h('div', { class: 'hf-hero-info' },
      h('b', {}, `${p.name}${p.id === view.me ? ' (vous)' : ''} — ${id.name}`),
      h('span', {}, `♥ ${p.hp}${p.armor ? ` · 🛡 ${p.armor}` : ''} · mana ${p.mana}/${p.maxMana}`),
      h('small', {}, `${p.handSize} carte${p.handSize > 1 ? 's' : ''} en main · ${p.deckSize} en deck`),
      ...(p.alive ? [] : [h('em', { class: 'hf-dead' }, 'éliminé')])));
  };
  /** Médaillon du héros du joueur : grand portrait, vie / mana / armure en pastilles. Cible des attaques adverses. */
  const medalEl = (p: PlayerView): HTMLElement => {
    const id = PEOPLE_IDENTITY[p.peopleId];
    return h('div', {
      class: `hf-hero hf-medal ${isTarget({ kind: 'hero', player: p.id }) ? 'target' : ''}`, 'data-player': p.id, role: 'button', tabindex: 0,
      'aria-label': `${p.name} : ${p.hp} points de vie, mana ${p.mana} sur ${p.maxMana}${p.armor ? `, armure ${p.armor}` : ''}`,
      title: `${id.name} — ${p.name}`,
      onclick: () => onHero(p),
    },
    artEl(peopleArtUrl(p.peopleId), { color: id.color, glyph: PEOPLE_GLYPH[p.peopleId], cls: 'round' }),
    h('span', { class: 'hf-badge hp', title: 'Points de vie' }, `♥${p.hp}`),
    h('span', { class: 'hf-badge mana', title: 'Mana' }, `${p.mana}/${p.maxMana}`),
    ...(p.armor ? [h('span', { class: 'hf-badge armor', title: 'Armure' }, `🛡${p.armor}`)] : []),
    ...(p.alive ? [] : [h('em', { class: 'hf-dead' }, 'éliminé')]));
  };
  const boardEl = (p: PlayerView): HTMLElement => h('div', { class: 'hf-board' }, ...p.board.map((m) => minionEl(m, {
    ready: p.id === view.me && ready.includes(m.uid),
    target: isTarget({ kind: 'minion', uid: m.uid }),
    selected: ui.mode.kind === 'attack' && ui.mode.uid === m.uid,
    summoning: fx.summon?.includes(m.uid),
    onClick: () => onMinion(p, m.uid),
  })));
  const zoneAttrs = (p: PlayerView, extra: string) => ({ class: `hf-player ${extra} ${p.alive ? '' : 'dead'}`, 'data-player': p.id, 'data-people': p.peopleId, style: `--c:${PEOPLE_IDENTITY[p.peopleId].color}` });
  const fan = (n: number) => h('div', { class: 'hf-fan' }, ...Array.from({ length: n }, (_, i) => {
    const b = backEl();
    b.setAttribute('style', `--i:${i};--n:${n}`);
    return b;
  }));
  const seats = view.players.filter((p) => p.id !== view.me);
  const seatPos = seats.length === 1 ? ['top'] : seats.length === 2 ? ['left', 'right'] : ['top', 'left', 'right'];
  // Table ronde : ombre, dessus en bois, un secteur par joueur (style de son peuple), bord.
  const peopleAt = (pos: string): PlayerView => (pos === 'mine' ? me : seats[seatPos.indexOf(pos as never)] ?? me);
  const discEl = (): HTMLElement => h('div', { class: 'hf-disc', 'aria-hidden': 'true' },
    h('div', { class: 'hf-shadow' }),
    h('div', { class: 'hf-surface' },
      h('div', { class: 'hf-felt' },
        ...sectorsFor(view.players.length).map((sec) => {
          const p = peopleAt(sec.pos);
          return h('div', { class: `hf-sector ${sec.pos}`, 'data-people': p.peopleId, 'data-player': p.id, style: `--a:${sec.start}deg;--w:${sec.width}deg` });
        }),
        // Ambiance : particules propres au peuple de chaque secteur (sous les cartes, sans effet sur les clics).
        ...sectorsFor(view.players.length).map((sec) => ambientEl(peopleAt(sec.pos).peopleId, sec)))),
    h('div', { class: 'hf-rim' }));
  const isSide = (i: number) => seatPos[i] === 'left' || seatPos[i] === 'right';
  const seat = (p: PlayerView, i: number): HTMLElement =>
    h('section', zoneAttrs(p, `hf-seat ${seatPos[i] ?? 'top'}`), heroEl(p), fan(p.handSize), ...(isSide(i) ? [] : [boardEl(p)]));
  // Les joueurs des bords posent leurs cartes sur leur côté de la table, entre leur place et le centre.
  const lane = (p: PlayerView, i: number): HTMLElement =>
    h('section', zoneAttrs(p, `hf-lane ${seatPos[i]}`), boardEl(p));
  const mine = (p: PlayerView): HTMLElement => h('section', zoneAttrs(p, 'hf-mine'), boardEl(p));

  const onHandClick = (i: number): void => {
    if (ui.mode.kind === 'powerDiscard') {
      if (ui.mode.indexes.includes(i)) ui.onAction({ type: 'heroPower', player: view.me, handIndex: i });
      return;
    }
    const a = analyzeCard(view, i);
    if (a.kind === 'direct') ui.onAction({ type: 'playCard', player: view.me, handIndex: i });
    else if (a.kind === 'target') ui.onMode({ kind: 'cardTarget', handIndex: i, targets: a.targets });
    else if (a.kind === 'blocked') ui.onBlocked(a.reason);
  };

  const hand = (me.hand ?? []).map((id, i) => {
    const a = myTurn && view.phase === 'play' ? analyzeCard(view, i) : null;
    const discardable = ui.mode.kind === 'powerDiscard' && ui.mode.indexes.includes(i);
    const reason = a ? (a.kind === 'blocked' ? a.reason : null) : (myTurn ? 'Les cartes se jouent pendant l’étape de jeu.' : 'Ce n’est pas votre tour.');
    const el = cardEl(id, { index: i, playable: a !== null && a.kind !== 'blocked', reason, onClick: () => onHandClick(i) });
    if (discardable) el.classList.add('target');
    el.setAttribute('style', `${el.getAttribute('style') ?? ''};--i:${i};--n:${(me.hand ?? []).length}`);
    return el;
  });

  const power = HERO_POWERS[me.peopleId];
  const pa = myTurn && view.phase === 'play' && me.alive ? analyzeHeroPower(view) : null;
  const powerBtn = h('button', {
    id: 'hero-power', 'aria-describedby': 'hero-power-tip', ...(pa && pa.kind !== 'blocked' ? {} : { disabled: true }),
    onclick: () => {
      const a = analyzeHeroPower(view);
      if (a.kind === 'direct') ui.onAction({ type: 'heroPower', player: view.me });
      else if (a.kind === 'target') ui.onMode({ kind: 'powerTarget', targets: a.targets });
      else if (a.kind === 'discard') ui.onMode({ kind: 'powerDiscard', indexes: a.indexes });
      else if (a.kind === 'blocked') ui.onBlocked(a.reason);
    },
  }, `${power.name} (${HERO_POWER_COST})`);
  // Infobulle : apparaît après 1 seconde de survol (aussi sur un bouton désactivé, d'où l'enveloppe).
  const why = pa ? (pa.kind === 'blocked' ? pa.reason : '') : (me.alive ? 'Disponible pendant votre étape de jeu.' : '');
  const tip = h('div', { class: 'hf-tip', id: 'hero-power-tip', role: 'tooltip' },
    h('b', {}, `${power.name} — ${HERO_POWER_COST} mana`),
    h('p', {}, power.description),
    h('small', {}, 'Une fois par tour.'),
    ...(why ? [h('small', { class: 'hf-tip-why' }, why)] : []));
  let tipTimer: ReturnType<typeof setTimeout> | null = null;
  const hideTip = () => { if (tipTimer) clearTimeout(tipTimer); tipTimer = null; tip.classList.remove('show'); };
  const powerWrap = h('span', {
    class: 'hf-power',
    onmouseenter: () => { hideTip(); tipTimer = setTimeout(() => { if (powerWrap.isConnected) tip.classList.add('show'); }, TIP_DELAY_MS); },
    onmouseleave: hideTip,
  }, powerBtn, tip);

  const current = view.players[view.current];
  const stepBtn = h('button', {
    id: 'next-step', class: 'primary', ...(myTurn ? {} : { disabled: true }),
    onclick: () => ui.onAction({ type: 'nextStep', player: view.me }),
  }, view.phase === 'combat' ? 'Terminer le tour' : 'Passer au combat');

  const banner: Node[] = [];
  if (view.finished) {
    banner.push(h('div', { class: 'card hf-end' },
      h('h2', {}, view.winner === view.me ? 'Vous avez gagné !' : `${view.players.find((p) => p.id === view.winner)?.name ?? 'Personne'} a gagné`),
      h('button', { class: 'primary', id: 'replay', onclick: () => ui.onReplay() }, 'Rejouer')));
  } else if (!me.alive) banner.push(h('div', { class: 'card hf-banner' }, 'Vous êtes éliminé : les IA terminent la partie.'));

  root.replaceChildren(h('div', { class: `hf-game ${ui.locked ? 'locked' : ''}` },
    ...(fx.cast ? [castEl(fx.cast)] : []),
    h('div', { class: 'hf-head' },
      h('div', {}, h('b', {}, `Manche ${view.round}`), ` — tour de ${current.name}`),
      h('span', { class: 'muted' }, `${view.players.length} joueurs`)),
    ...(ui.error ? [h('p', { class: 'error hf-toast', role: 'alert' }, ui.error)] : []),
    ...banner,
    h('div', { class: `hf-table ${seats.some((_, i) => isSide(i)) ? 'sides' : ''}` },
      discEl(),
      ...seats.map(seat),
      ...seats.flatMap((p, i) => (isSide(i) ? [lane(p, i)] : [])),
      mine(me),
      h('div', { class: 'hf-bottom' },
        h('div', { class: 'hf-dock' },
          // Gauche : médaillon du héros, nom et deck.
          h('div', { class: 'hf-dock-left' }, medalEl(me),
            h('div', { class: 'hf-me-name' }, h('b', {}, `${me.name} (vous)`), h('small', {}, PEOPLE_IDENTITY[me.peopleId].name)),
            h('div', { class: 'hf-deck', title: 'Votre deck' }, h('b', {}, String(me.deckSize)), h('small', {}, 'deck'))),
          // Centre : phases et compteur, puis la main.
          h('div', { class: 'hf-dock-center' },
            h('div', { class: 'hf-phasebar' },
              h('div', { class: 'steps' },
                h('span', { class: `step ${view.phase === 'play' ? 'current' : ''}` }, 'Jeu'),
                h('span', { class: `step ${view.phase === 'combat' ? 'current' : ''}` }, 'Combat')),
              ...(myTurn ? [h('span', { class: 'timer', id: 'timer' }, `${ui.secondsLeft} s`)] : [])),
            h('div', { class: 'hf-hand' }, ...hand)),
          // Droite : pouvoir du peuple et bouton d'action.
          h('div', { class: 'hf-dock-right hf-controls' }, powerWrap, stepBtn,
            ...(ui.mode.kind !== 'idle' ? [h('button', { id: 'cancel-mode', onclick: () => ui.onMode({ kind: 'idle' }) }, 'Annuler')] : []),
            ...(ui.mode.kind === 'powerDiscard' ? [h('small', { class: 'muted' }, 'Choisissez la carte à défausser.')] : []))))),
    h('details', { class: 'hf-log' }, h('summary', {}, 'Journal'), h('ul', {}, ...view.log.slice(-10).map((l) => h('li', {}, l))))));
}
