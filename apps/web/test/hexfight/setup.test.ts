import { describe, it, expect, vi } from 'vitest';
import { showSetup } from '../../src/games/hexfight/setup';

describe('setup HexFight', () => {
  it('soumission : IA et nom par défaut', () => {
    const root = document.createElement('div');
    const onStart = vi.fn();
    showSetup(root, onStart);
    (root.querySelector('#setup-ai') as HTMLSelectElement).value = '3';
    (root.querySelector('#setup-name') as HTMLInputElement).value = '   ';
    root.querySelector('form')!.dispatchEvent(new Event('submit', { cancelable: true }));
    expect(onStart).toHaveBeenCalledWith(expect.objectContaining({ aiCount: 3, name: 'Joueur' }));
  });
});
