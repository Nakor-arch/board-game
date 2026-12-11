import { CARDS } from '@boardgame/hexfight';
import type { CardDef, Minion } from '@boardgame/hexfight';
import { PEOPLE_IDENTITY } from '@boardgame/shared';
import { h } from '../../dom';
import { CARD_BACK_URL, artEl, cardArtUrl, creatureArtUrl } from './art';
import { describeCard } from '@boardgame/hexfight';

const NEUTRAL = '#64748b';
export const cardColor = (c: CardDef | undefined): string => (c?.peopleId ? PEOPLE_IDENTITY[c.peopleId].color : NEUTRAL);
const glyphOf = (c: CardDef | undefined): string => (c?.type === 'spell' ? '✦' : '⚔');

export function cardEl(cardId: string, o: { index: number; playable: boolean; reason: string | null; onClick: () => void }): HTMLElement {
  const c = CARDS[cardId];
  const el = h('div', {
    class: `hf-card ${c.type} ${o.playable ? 'playable' : 'blocked'}`,
    style: `--c:${cardColor(c)}`,
    'data-hand-index': o.index, 'data-card': cardId, role: 'button', tabindex: 0,
    ...(o.reason ? { title: o.reason } : {}),
    onclick: o.onClick,
  },
  h('span', { class: 'hf-cost' }, String(c.cost)),
  h('b', { class: 'hf-name' }, c.name),
  artEl(cardArtUrl(cardId), { color: cardColor(c), glyph: glyphOf(c) }),
  h('span', { class: 'hf-text' }, describeCard(c)),
  ...(c.type === 'minion'
    ? [h('span', { class: 'hf-stats' }, h('span', { class: 'hf-atk' }, String(c.attack)), '/', h('span', { class: 'hf-hp' }, String(c.health)))]
    : [h('span', { class: 'hf-stats spell' }, 'Sort')]));
  if (!o.playable && o.reason) el.append(h('small', { class: 'hf-why' }, o.reason));
  return el;
}

export function minionEl(m: Minion, o: { ready: boolean; target: boolean; selected: boolean; summoning?: boolean; onClick: () => void }): HTMLElement {
  const c = CARDS[m.cardId];
  const attack = m.attack + m.bonusAttack;
  const taunt = m.keywords.includes('taunt');
  const cls = ['hf-minion', o.ready ? 'ready' : '', m.exhausted ? 'exhausted' : '', o.target ? 'target' : '', o.selected ? 'selected' : '', taunt ? 'taunt' : '', o.summoning ? 'summoning' : '']
    .filter(Boolean).join(' ');
  // La carte posée reste sur la table, grisée, fondue dans le feutre ; la créature se matérialise dessus.
  return h('div', { class: cls, style: `--c:${cardColor(c)}`, 'data-uid': m.uid, role: 'button', tabindex: 0, onclick: o.onClick },
    h('div', { class: 'hf-base' },
      artEl(cardArtUrl(m.cardId), { color: cardColor(c), glyph: glyphOf(c), cls: 'thumb' }),
      h('b', { class: 'hf-name' }, c?.name ?? m.cardId),
      h('span', { class: 'hf-stats' }, h('span', { class: 'hf-atk' }, String(attack)), '/', h('span', { class: 'hf-hp' }, String(m.health))),
      ...(taunt ? [h('small', { class: 'hf-kw' }, 'Provocation')] : []),
      ...(m.keywords.includes('charge') ? [h('small', { class: 'hf-kw' }, 'Charge')] : []),
      h('small', { class: 'hf-state' }, m.exhausted ? 'épuisé' : m.attacked ? 'a attaqué' : 'prêt')),
    h('div', { class: 'hf-creature' }, artEl(creatureArtUrl(m.cardId), { color: cardColor(c), glyph: glyphOf(c), cls: 'round' })));
}

/** Carte jouée (sort) montrée un instant au centre de la table. */
export function castEl(cardId: string): HTMLElement {
  const el = cardEl(cardId, { index: -1, playable: true, reason: null, onClick: () => {} });
  el.removeAttribute('data-hand-index');
  el.removeAttribute('role');
  el.removeAttribute('tabindex');
  return h('div', { class: 'hf-cast' }, el);
}

/** Dos de carte : n'expose rien du contenu de la main. */
export function backEl(): HTMLElement {
  return h('div', { class: 'hf-back' }, artEl(CARD_BACK_URL, { color: '#334155', glyph: '' }));
}
