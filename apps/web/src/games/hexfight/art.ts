import type { PeopleId } from '@boardgame/shared';
import { h } from '../../dom';

export const ART_BASE = '/art';
export const cardArtUrl = (id: string): string => `${ART_BASE}/cards/${id}.webp`;
export const creatureArtUrl = (id: string): string => `${ART_BASE}/creatures/${id}.webp`;
export const peopleArtUrl = (id: PeopleId): string => `${ART_BASE}/peoples/${id}.webp`;
export const CARD_BACK_URL = `${ART_BASE}/card-back.webp`;

export const PEOPLE_GLYPH: Record<PeopleId, string> = {
  sylvains: '🌲', fermiers: '🌾', nains: '⛏', nomades: '🐪', marchands: '💰', orques: '🪓',
};

/**
 * Zone d'illustration : un substitut (dégradé + symbole) toujours présent, recouvert par l'image
 * si elle existe. Une erreur de chargement retire l'image et laisse le substitut.
 */
export function artEl(url: string, o: { color: string; glyph: string; cls?: string }): HTMLElement {
  const el = h('div', { class: `hf-art ${o.cls ?? ''}`.trim(), style: `--art:${o.color}`, 'data-glyph': o.glyph });
  el.append(h('span', { class: 'hf-glyph' }, o.glyph));
  const img = document.createElement('img');
  img.alt = '';
  img.loading = 'lazy';
  img.src = url;
  img.addEventListener('error', () => { img.remove(); el.classList.add('fallback'); });
  el.append(img);
  return el;
}
