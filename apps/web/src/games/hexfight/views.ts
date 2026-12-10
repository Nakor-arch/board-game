import { CARDS } from '@boardgame/hexfight';
import type { Minion } from '@boardgame/hexfight';
import { h } from '../../dom';
import { describeCard } from './cardText';

export function cardEl(cardId: string, o: { index: number; playable: boolean; reason: string | null; onClick: () => void }): HTMLElement {
  const c = CARDS[cardId];
  const el = h('div', {
    class: `hf-card ${c.type} ${o.playable ? 'playable' : 'blocked'}`,
    'data-hand-index': o.index, 'data-card': cardId, role: 'button', tabindex: 0,
    ...(o.reason ? { title: o.reason } : {}),
    onclick: o.onClick,
  },
  h('span', { class: 'hf-cost' }, String(c.cost)),
  h('b', { class: 'hf-name' }, c.name),
  ...(c.type === 'minion' ? [h('span', { class: 'hf-stats' }, `${c.attack}/${c.health}`)] : [h('span', { class: 'hf-stats' }, 'Sort')]),
  h('span', { class: 'hf-text' }, describeCard(c)));
  if (!o.playable && o.reason) el.append(h('small', { class: 'hf-why' }, o.reason));
  return el;
}

export function minionEl(m: Minion, o: { ready: boolean; target: boolean; selected: boolean; onClick: () => void }): HTMLElement {
  const name = CARDS[m.cardId]?.name ?? m.cardId;
  const attack = m.attack + m.bonusAttack;
  const cls = ['hf-minion', o.ready ? 'ready' : '', m.exhausted ? 'exhausted' : '', o.target ? 'target' : '', o.selected ? 'selected' : '']
    .filter(Boolean).join(' ');
  return h('div', { class: cls, 'data-uid': m.uid, role: 'button', tabindex: 0, onclick: o.onClick },
    h('b', {}, name),
    h('span', { class: 'hf-stats' }, `${attack}/${m.health}`),
    ...(m.keywords.includes('taunt') ? [h('small', { class: 'hf-kw' }, 'Provocation')] : []),
    ...(m.keywords.includes('charge') ? [h('small', { class: 'hf-kw' }, 'Charge')] : []),
    h('small', { class: 'hf-state' }, m.exhausted ? 'épuisé' : m.attacked ? 'a attaqué' : 'prêt'));
}
