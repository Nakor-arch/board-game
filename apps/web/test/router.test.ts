import { describe, it, expect, vi, beforeEach } from 'vitest';
import type { GameEntry } from '../src/games/registry';
import { startRouter } from '../src/router';

function fake(id: string) {
  const dispose = vi.fn();
  const mount = vi.fn(() => dispose);
  const g: GameEntry = { id, title: id, description: '', available: true, mount };
  return { g, mount, dispose };
}
const go = (hash: string) => { location.hash = hash; window.dispatchEvent(new Event('hashchange')); };

describe('routeur', () => {
  beforeEach(() => { location.hash = ''; });

  it('hash vide ou inconnu : accueil, sans erreur', () => {
    const a = fake('a');
    const root = document.createElement('div');
    const stop = startRouter(root, [a.g]);
    expect(root.querySelector('.home')).not.toBeNull();
    go('#/nimporte');
    expect(root.querySelector('.home')).not.toBeNull();
    expect(a.mount).not.toHaveBeenCalled();
    stop();
  });

  it('monte le jeu, change de jeu, revient à l’accueil', () => {
    const a = fake('a'), b = fake('b');
    const root = document.createElement('div');
    const stop = startRouter(root, [a.g, b.g]);
    go('#/a');
    expect(a.mount).toHaveBeenCalledTimes(1);
    expect(root.querySelector('a.back-link[href="#/"]')).not.toBeNull();
    go('#/b');
    expect(a.dispose).toHaveBeenCalledTimes(1);
    expect(b.mount).toHaveBeenCalledTimes(1);
    go('#/');
    expect(b.dispose).toHaveBeenCalledTimes(1);
    expect(root.querySelector('.back-link')).toBeNull();
    stop();
  });

  it('revenir sur le même jeu le remonte à neuf', () => {
    const a = fake('a');
    const root = document.createElement('div');
    const stop = startRouter(root, [a.g]);
    go('#/a'); go('#/'); go('#/a');
    expect(a.mount).toHaveBeenCalledTimes(2);
    stop();
  });

  it('la fonction d’arrêt dispose le jeu courant et ignore hashchange', () => {
    const a = fake('a');
    const root = document.createElement('div');
    const stop = startRouter(root, [a.g]);
    go('#/a');
    stop();
    expect(a.dispose).toHaveBeenCalledTimes(1);
    go('#/');
    go('#/a');
    expect(a.mount).toHaveBeenCalledTimes(1);
  });
});
