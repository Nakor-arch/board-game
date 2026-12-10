import { RESOURCES } from '@boardgame/engine';
import type { Bag, GameView, Resource } from '@boardgame/engine';
import { h } from '../../dom';

export const RESOURCE_LABELS: Record<Resource, string> = { wood: 'Bois', wheat: 'Blé', stone: 'Pierre', iron: 'Fer' };

export function tradePanel(view: GameView, enabled: boolean, onPropose: (to: string, give: Partial<Bag>, get: Partial<Bag>) => void): HTMLElement {
  const others = view.players.filter((p) => p.id !== view.me);
  const to = h('select', { id: 'trade-to' }, ...others.map((p) => h('option', { value: p.id }, p.name)));
  const inputs: Record<'give' | 'get', Record<Resource, HTMLInputElement>> = { give: {} as never, get: {} as never };
  const rowFor = (side: 'give' | 'get', label: string) =>
    h('div', { class: 'row' }, h('b', {}, label),
      ...RESOURCES.map((r) => {
        const input = h('input', { type: 'number', min: 0, step: 1, value: 0, id: `trade-${side}-${r}`, title: RESOURCE_LABELS[r] });
        inputs[side][r] = input;
        return h('label', { class: 'muted' }, RESOURCE_LABELS[r] + ' ', input);
      }));
  const read = (side: 'give' | 'get') => {
    const out: Partial<Bag> = {};
    for (const r of RESOURCES) { const n = Math.floor(Number(inputs[side][r].value)); if (n > 0) out[r] = n; }
    return out;
  };
  return h('div', { class: 'card' }, h('h3', {}, 'Échanger avec un voisin'),
    h('div', { class: 'row' }, 'Avec ', to),
    rowFor('give', 'Je donne'), rowFor('get', 'Je reçois'),
    h('button', { disabled: !enabled, onclick: () => onPropose(to.value, read('give'), read('get')) }, 'Proposer'));
}
