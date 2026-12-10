import { describe, it, expect } from 'vitest';
import { GAMES } from '../src/games/registry';
import { renderHome } from '../src/home';

describe('accueil', () => {
  it('un lien par jeu, badge bientôt seulement pour un jeu indisponible', () => {
    const root = document.createElement('div');
    renderHome(root, GAMES);
    expect(root.querySelector('a[href="#/smallcatan"]')).not.toBeNull();
    expect(root.querySelector('a[href="#/hexfight"]')).not.toBeNull();
    expect(root.querySelectorAll('.soon-badge')).toHaveLength(0);
    const root2 = document.createElement('div');
    renderHome(root2, GAMES.map((g) => (g.id === 'hexfight' ? { ...g, available: false } : g)));
    expect(root2.querySelectorAll('.soon-badge')).toHaveLength(1);
    expect(root2.querySelector('a[href="#/hexfight"] .soon-badge')).not.toBeNull();
  });
});
