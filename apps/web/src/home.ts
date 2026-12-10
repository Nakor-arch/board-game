import type { GameEntry } from './games/registry';
import { h } from './dom';

export function renderHome(root: HTMLElement, games: GameEntry[]): void {
  root.replaceChildren(
    h('main', { class: 'home' },
      h('h1', {}, 'Jeux de plateau'),
      h('p', { class: 'muted' }, 'Choisissez un jeu.'),
      h('div', { class: 'games' }, ...games.map((g) =>
        h('a', { class: 'game-card', href: `#/${g.id}`, 'data-game': g.id },
          h('h2', {}, g.title, ...(g.available ? [] : [' ', h('span', { class: 'pill soon-badge' }, 'bientôt')])),
          h('p', {}, g.description))))));
}
