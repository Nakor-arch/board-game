import type { GameEntry } from './games/registry';
import { renderHome } from './home';
import { h } from './dom';

export function startRouter(root: HTMLElement, games: GameEntry[]): () => void {
  let dispose: (() => void) | null = null;

  function route(): void {
    dispose?.();
    dispose = null;
    const id = location.hash.replace(/^#\/?/, '');
    const game = games.find((g) => g.id === id);
    if (!game) { renderHome(root, games); return; }
    const holder = h('div', { class: 'game-root' });
    root.replaceChildren(h('a', { class: 'back-link', href: '#/' }, '← Accueil'), holder);
    dispose = game.mount(holder);
  }

  window.addEventListener('hashchange', route);
  route();
  return () => {
    window.removeEventListener('hashchange', route);
    dispose?.();
    dispose = null;
  };
}
