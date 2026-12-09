// @vitest-environment jsdom
import { describe, it, expect, vi } from 'vitest';
import { newGame } from '@boardgame/engine';
import { GameController } from '../src/controller';
import { renderGame } from '../src/hud';
import type { UI } from '../src/hud';

const mkUI = (over: Partial<UI> = {}): UI => ({
  selected: null, error: '', notices: [], secondsLeft: 30,
  onSelect: vi.fn(), onAction: vi.fn(), onReplay: vi.fn(), ...over,
});
const controller = () => new GameController(newGame({ seed: 2, difficulty: 'normal', players: [{ id: 'human', name: 'Moi', isAI: false }, { id: 'ai0', name: 'IA', isAI: true }] }), 'human');

describe('HUD', () => {
  it('se rend sans erreur avec les IA dont le coffre est caché', () => {
    const root = document.createElement('div');
    renderGame(root, controller().view, mkUI());
    expect(root.querySelectorAll('polygon').length).toBe(61);
    expect(root.textContent).toContain('Fin de tour');
    expect(root.textContent).toContain('Coffre');
  });
  it('Fin de tour envoie l’action avec le bon joueur', () => {
    const root = document.createElement('div'); const onAction = vi.fn();
    renderGame(root, controller().view, mkUI({ onAction }));
    [...root.querySelectorAll('button')].find((b) => b.textContent === 'Fin de tour')!.click();
    expect(onAction).toHaveBeenCalledWith({ type: 'endTurn', player: 'human' });
  });
  it('la sélection d’une case voisine neutre propose de la prendre', () => {
    const c = controller(); const start = c.state.tiles.find((t) => t.owner === 'human')!;
    const root = document.createElement('div');
    const onAction = vi.fn();
    renderGame(root, c.view, mkUI({ selected: { q: start.hex.q, r: start.hex.r - 1 }, onAction }));
    const take = [...root.querySelectorAll('button')].find((b) => b.textContent === 'Prendre la case');
    expect(take).toBeTruthy();
  });
  it('hors de mon tour, les boutons d’action sont désactivés', () => {
    const c = controller(); c.state = { ...c.state, current: 1 };
    const root = document.createElement('div');
    renderGame(root, c.view, mkUI());
    expect([...root.querySelectorAll('button')].find((b) => b.textContent === 'Fin de tour')!.disabled).toBe(true);
  });
});
