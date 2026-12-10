import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { mount } from '../../src/games/hexfight';
import { drain } from './helpers';

const q = (root: HTMLElement, sel: string) => root.querySelector(sel) as HTMLElement | null;
function start(): { root: HTMLElement; dispose: () => void } {
  const root = document.createElement('div');
  document.body.appendChild(root);
  const dispose = mount(root);
  q(root, 'form')!.dispatchEvent(new Event('submit', { cancelable: true }));
  q(root, 'button.hf-choice')!.click();
  drain(root);
  return { root, dispose };
}

describe('parcours HexFight', () => {
  beforeEach(() => { vi.useFakeTimers(); vi.spyOn(Math, 'random').mockReturnValue(0.37); });
  afterEach(() => { vi.restoreAllMocks(); vi.useRealTimers(); document.body.replaceChildren(); });

  it('table au tour de l’humain avec chrono ; jouer une carte puis passer les étapes', () => {
    const { root, dispose } = start();
    expect(q(root, '#timer')!.textContent).toBe('15 s');
    const handBefore = root.querySelectorAll('.hf-hand .hf-card').length;
    const playable = q(root, '.hf-card.playable');
    if (playable && !playable.textContent?.match(/Sort/)) {
      playable.click();
      expect(root.querySelectorAll('.hf-hand .hf-card').length).toBe(handBefore - 1);
    }
    q(root, '#next-step')!.click();
    drain(root);
    expect(q(root, '#next-step')!.textContent).toBe('Terminer le tour');
    expect(q(root, '#timer')!.textContent).toBe('15 s');
    q(root, '#next-step')!.click();
    drain(root);
    expect(q(root, '#next-step')!.textContent).toBe('Passer au combat');
    dispose();
  });
  it('chrono : 15 s en jeu puis 15 s en combat envoient un timeout', () => {
    const { root, dispose } = start();
    vi.advanceTimersByTime(15_500);
    expect(q(root, '#next-step')!.textContent).toBe('Terminer le tour');
    const round = q(root, '.hf-head div')!.textContent;
    vi.advanceTimersByTime(16_500);
    expect(q(root, '.hf-head div')!.textContent).not.toBe(round);
    drain(root);
    dispose();
  });
  it('carte bloquée : la raison s’affiche, rien n’est joué', () => {
    const { root, dispose } = start();
    const blocked = q(root, '.hf-card.blocked');
    expect(blocked).not.toBeNull();
    const n = root.querySelectorAll('.hf-hand .hf-card').length;
    blocked!.click();
    expect(q(root, '.error')!.textContent!.length).toBeGreaterThan(0);
    expect(root.querySelectorAll('.hf-hand .hf-card').length).toBe(n);
    dispose();
  });
  it('partie menée à son terme : bandeau de fin, Rejouer ramène à la configuration', () => {
    const { root, dispose } = start();
    for (let i = 0; i < 3000 && !q(root, '#replay'); i++) {
      drain(root);
      if (q(root, '#replay')) break;
      if (q(root, '#next-step')?.hasAttribute('disabled')) break;
      q(root, '#next-step')!.click();
    }
    expect(q(root, '#replay')).not.toBeNull();
    q(root, '#replay')!.click();
    expect(q(root, 'form.setup')).not.toBeNull();
    dispose();
  });
});
