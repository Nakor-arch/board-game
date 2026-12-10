import { describe, it, expect, vi } from 'vitest';
import { newGame, viewFor } from '@boardgame/hexfight';
import { TIP_DELAY_MS, renderGame } from '../../src/games/hexfight/hud';
import type { Mode, UI } from '../../src/games/hexfight/hud';
import { mk, mkState, v } from './helpers';

function ui(mode: Mode = { kind: 'idle' }): UI & { [k: string]: any } {
  return { mode, error: '', secondsLeft: 20, onAction: vi.fn(), onMode: vi.fn(), onBlocked: vi.fn(), onReplay: vi.fn() };
}
const render = (s: ReturnType<typeof mkState>, u: UI) => {
  const root = document.createElement('div');
  renderGame(root, v(s), u);
  return root;
};
const click = (el: Element | null) => (el as HTMLElement).click();

describe('hud HexFight', () => {
  it('draft : 3 choix avec pouvoir et cartes, clic → choosePeople', () => {
    const s = newGame({ seed: 2, players: [{ id: 'human', name: 'Moi', isAI: false }, { id: 'ai0', name: 'IA', isAI: true }], draft: true });
    const u = ui();
    const root = document.createElement('div');
    renderGame(root, viewFor(s, 'human'), u);
    const buttons = root.querySelectorAll('button.hf-choice');
    expect(buttons).toHaveLength(3);
    expect(buttons[0].textContent).toMatch(/Pouvoir/);
    expect(buttons[0].textContent).toMatch(/Cartes/);
    click(buttons[0]);
    expect(u.onAction).toHaveBeenCalledWith({ type: 'choosePeople', player: 'human', peopleId: s.draft!.offers[0] });
    expect(root.querySelector('#timer')).toBeNull();
  });
  it('main : jouable / bloquée avec raison, pas de cartes adverses dans le DOM', () => {
    const s = mkState(2); s.players[0].hand = ['recrue', 'geant']; s.players[0].mana = 2;
    s.players[1].hand = ['colosse', 'capitaine'];
    const root = render(s, ui());
    expect(root.querySelector('[data-hand-index="0"]')!.classList.contains('playable')).toBe(true);
    const blocked = root.querySelector('[data-hand-index="1"]')!;
    expect(blocked.classList.contains('blocked')).toBe(true);
    expect(blocked.getAttribute('title')).toBeTruthy();
    expect(root.innerHTML).not.toMatch(/colosse|capitaine|Colosse|Capitaine/);
    expect(root.textContent).toMatch(/2 cartes en main/);
  });
  it('clics sur la main : direct, ciblage, bloqué', () => {
    const s = mkState(2); s.players[0].hand = ['recrue', 'eclair', 'geant']; s.players[0].mana = 3;
    const u = ui();
    const root = render(s, u);
    click(root.querySelector('[data-hand-index="0"]'));
    expect(u.onAction).toHaveBeenCalledWith({ type: 'playCard', player: 'human', handIndex: 0 });
    click(root.querySelector('[data-hand-index="1"]'));
    expect(u.onMode).toHaveBeenCalledWith(expect.objectContaining({ kind: 'cardTarget', handIndex: 1 }));
    (u.onAction as any).mockClear();
    click(root.querySelector('[data-hand-index="2"]'));
    expect(u.onBlocked).toHaveBeenCalledWith(expect.any(String));
    expect(u.onAction).not.toHaveBeenCalled();
  });
  it('mode cardTarget : cibles surlignées, clic joue la carte, annuler repasse idle', () => {
    const s = mkState(2); s.players[0].hand = ['eclair']; s.players[0].mana = 3; s.players[1].board = [mk(5)];
    const u = ui({ kind: 'cardTarget', handIndex: 0, targets: [{ kind: 'hero', player: 'ai0' }, { kind: 'minion', uid: 5 }] });
    const root = render(s, u);
    expect(root.querySelector('.hf-hero[data-player="ai0"]')!.classList.contains('target')).toBe(true);
    expect(root.querySelector('.hf-hero[data-player="human"]')!.classList.contains('target')).toBe(false);
    click(root.querySelector('.hf-minion[data-uid="5"]'));
    expect(u.onAction).toHaveBeenCalledWith({ type: 'playCard', player: 'human', handIndex: 0, target: { kind: 'minion', uid: 5 } });
    click(root.querySelector('#cancel-mode'));
    expect(u.onMode).toHaveBeenCalledWith({ kind: 'idle' });
  });
  it('combat : attaquant prêt, cible, désélection', () => {
    const s = mkState(2); s.phase = 'combat';
    s.players[0].board = [mk(1), mk(2, 'soldat', { exhausted: true })]; s.players[1].board = [];
    let u = ui();
    let root = render(s, u);
    expect(root.querySelector('.hf-minion[data-uid="1"]')!.classList.contains('ready')).toBe(true);
    expect(root.querySelector('.hf-minion[data-uid="2"]')!.classList.contains('ready')).toBe(false);
    click(root.querySelector('.hf-minion[data-uid="1"]'));
    expect(u.onMode).toHaveBeenCalledWith({ kind: 'attack', uid: 1, targets: [{ kind: 'hero', player: 'ai0' }] });
    u = ui({ kind: 'attack', uid: 1, targets: [{ kind: 'hero', player: 'ai0' }] });
    root = render(s, u);
    click(root.querySelector('.hf-hero[data-player="ai0"]'));
    expect(u.onAction).toHaveBeenCalledWith({ type: 'attack', player: 'human', attacker: 1, target: { kind: 'hero', player: 'ai0' } });
    click(root.querySelector('.hf-minion[data-uid="1"]'));
    expect(u.onMode).toHaveBeenCalledWith({ kind: 'idle' });
  });
  it('pouvoir de héros : direct, ciblage, défausse, désactivé hors tour', () => {
    let s = mkState(2, ['nains', 'orques']); s.players[0].mana = 3;
    let u = ui(); let root = render(s, u);
    click(root.querySelector('#hero-power'));
    expect(u.onAction).toHaveBeenCalledWith({ type: 'heroPower', player: 'human' });
    s = mkState(2, ['orques', 'nains']); s.players[0].mana = 3; s.players[0].board = [mk(1)];
    u = ui(); root = render(s, u);
    click(root.querySelector('#hero-power'));
    expect(u.onMode).toHaveBeenCalledWith(expect.objectContaining({ kind: 'powerTarget' }));
    s = mkState(2, ['marchands', 'nains']); s.players[0].mana = 3; s.players[0].hand = ['recrue', 'soldat'];
    u = ui(); root = render(s, u);
    click(root.querySelector('#hero-power'));
    expect(u.onMode).toHaveBeenCalledWith(expect.objectContaining({ kind: 'powerDiscard' }));
    u = ui({ kind: 'powerDiscard', indexes: [0, 1] }); root = render(s, u);
    click(root.querySelector('[data-hand-index="1"]'));
    expect(u.onAction).toHaveBeenCalledWith({ type: 'heroPower', player: 'human', handIndex: 1 });
    s.current = 1;
    expect((render(s, ui()).querySelector('#hero-power') as HTMLButtonElement).disabled).toBe(true);
  });
  it('bouton d’étape : libellés et désactivation', () => {
    const s = mkState(2);
    let u = ui(); let root = render(s, u);
    const b = root.querySelector('#next-step') as HTMLButtonElement;
    expect(b.textContent).toBe('Passer au combat');
    click(b);
    expect(u.onAction).toHaveBeenCalledWith({ type: 'nextStep', player: 'human' });
    s.phase = 'combat';
    expect(render(s, u).querySelector('#next-step')!.textContent).toBe('Terminer le tour');
    s.current = 1;
    expect((render(s, u).querySelector('#next-step') as HTMLButtonElement).disabled).toBe(true);
    expect(render(s, u).querySelector('#timer')).toBeNull();
  });
  it('éliminé, couleurs de peuple, journal limité à 10', () => {
    const s = mkState(3, ['orques', 'nains', 'sylvains']);
    s.players[1].alive = false;
    s.log = Array.from({ length: 25 }, (_, i) => `ligne ${i}`);
    const root = render(s, ui());
    expect(root.querySelector('.hf-player[data-player="ai0"]')!.textContent).toMatch(/éliminé/);
    expect((root.querySelector('.hf-player[data-player="human"]') as HTMLElement).style.getPropertyValue('--c')).toBe('#b91c1c');
    expect(root.querySelectorAll('.hf-log li')).toHaveLength(10);
  });
  it('fin de partie et humain éliminé', () => {
    const s = mkState(2); s.finished = true; s.winner = 'human';
    const u = ui();
    let root = render(s, u);
    expect(root.textContent).toMatch(/Vous avez gagné/);
    click(root.querySelector('#replay'));
    expect(u.onReplay).toHaveBeenCalled();
    s.winner = 'ai0';
    expect(render(s, u).textContent).toMatch(/IA 1 a gagné/);
    const t = mkState(3); t.players[0].alive = false;
    root = render(t, ui());
    expect(root.textContent).toMatch(/Vous êtes éliminé/);
  });

  it('infobulle du pouvoir : après 1 seconde de survol, masquée en quittant', () => {
    vi.useFakeTimers();
    try {
      const s = mkState(2, ['nains', 'orques']); s.players[0].mana = 3;
      const root = document.createElement('div');
      document.body.appendChild(root);
      renderGame(root, v(s), ui());
      const wrap = root.querySelector('.hf-power')!;
      const tip = root.querySelector('.hf-tip') as HTMLElement;
      expect(tip.textContent).toMatch(/Bouclier de pierre/);
      expect(tip.textContent).toMatch(/\+2 armure/);
      wrap.dispatchEvent(new Event('mouseenter'));
      vi.advanceTimersByTime(TIP_DELAY_MS - 100);
      expect(tip.classList.contains('show')).toBe(false);
      vi.advanceTimersByTime(150);
      expect(tip.classList.contains('show')).toBe(true);
      wrap.dispatchEvent(new Event('mouseleave'));
      expect(tip.classList.contains('show')).toBe(false);
      wrap.dispatchEvent(new Event('mouseenter'));
      vi.advanceTimersByTime(500);
      wrap.dispatchEvent(new Event('mouseleave'));
      vi.advanceTimersByTime(2000);
      expect(tip.classList.contains('show')).toBe(false);
      root.remove();
    } finally { vi.useRealTimers(); }
  });
  it('infobulle sur un pouvoir indisponible : donne la raison', () => {
    const s = mkState(2, ['nains', 'orques']); s.players[0].mana = 0;
    const root = document.createElement('div');
    renderGame(root, v(s), ui());
    expect((root.querySelector('#hero-power') as HTMLButtonElement).disabled).toBe(true);
    expect(root.querySelector('.hf-tip-why')!.textContent!.length).toBeGreaterThan(0);
  });
});
