import { h } from '../../dom';

export function mount(root: HTMLElement): () => void {
  root.replaceChildren(h('div', { class: 'card soon' }, h('h1', {}, 'HexFight'), h('p', { class: 'muted' }, 'Ce jeu arrive bientôt.')));
  return () => root.replaceChildren();
}
