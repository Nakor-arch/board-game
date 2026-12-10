// @vitest-environment jsdom
import { describe, it, expect, vi } from 'vitest';
import { newGame, placementSpots } from '@boardgame/engine';
import { GameController } from '../../src/games/smallcatan/controller';
import { renderGame } from '../../src/games/smallcatan/hud';
import type { UI } from '../../src/games/smallcatan/hud';

const mkUI = (over: Partial<UI> = {}): UI => ({
  selected: null, error: '', notices: [], secondsLeft: 10,
  onSelect: vi.fn(), onAction: vi.fn(), onReplay: vi.fn(), ...over,
});
const controller = () => new GameController(newGame({ seed: 2, players: [{ id: 'human', name: 'Moi', isAI: false }, { id: 'ai0', name: 'IA', isAI: true }] }), 'human');
const button = (root: HTMLElement, label: string) => [...root.querySelectorAll('button')].find((b) => b.textContent === label)!;

describe('HUD par étape', () => {
  it('terraformation : trois piles avec leur taille, aucune pose avant la pioche', () => {
    const root = document.createElement('div');
    renderGame(root, controller().view, mkUI());
    for (const n of [1, 2, 3]) expect(button(root, `Pile ${n} (8)`)).toBeTruthy();
    expect(root.querySelector('.step.current')!.textContent).toContain('Terraformation');
    expect(root.querySelectorAll('polygon.spot').length).toBe(0);
  });
  it('piocher envoie l’action avec le bon joueur et le bon numéro de pile', () => {
    const root = document.createElement('div'); const onAction = vi.fn();
    renderGame(root, controller().view, mkUI({ onAction }));
    button(root, 'Pile 2 (8)').click();
    expect(onAction).toHaveBeenCalledWith({ type: 'drawTile', player: 'human', pile: 1 });
  });
  it('après la pioche : le terrain est annoncé et les emplacements sont cliquables', () => {
    const c = controller(); expect(c.dispatch({ type: 'drawTile', player: 'human', pile: 0 })).toBeNull();
    const root = document.createElement('div'); const onAction = vi.fn();
    renderGame(root, c.view, mkUI({ onAction }));
    expect(root.querySelector('#step-card')!.textContent).toContain('Vous avez pioché');
    const spots = placementSpots(c.view.tiles, c.view.cols, c.view.rows);
    expect(root.querySelectorAll('polygon.spot').length).toBe(spots.length);
    (root.querySelector('polygon.spot') as unknown as HTMLElement).dispatchEvent(new Event('click'));
    expect(onAction).toHaveBeenCalledWith(expect.objectContaining({ type: 'placeTile', player: 'human' }));
  });
  it('recrutement : recruter ou passer, avec la raison si c’est impossible', () => {
    const c = controller(); c.state = { ...c.state, phase: 'recruit' };
    c.state.players[0].reserve = { wood: 0, wheat: 0, stone: 0, iron: 0 };
    const root = document.createElement('div'); const onAction = vi.fn();
    renderGame(root, c.view, mkUI({ onAction }));
    const recruit = [...root.querySelectorAll('.action')].find((a) => a.textContent!.includes('Recruter'))!;
    expect(recruit.querySelector('button')!.disabled).toBe(true);
    expect(recruit.querySelector('.why')!.textContent).toMatch(/\S/);
    button(root, 'Passer à la conquête').click();
    expect(onAction).toHaveBeenCalledWith({ type: 'nextStep', player: 'human' });
  });
  it('conquête : Fin de tour et compte des cases à prendre', () => {
    const c = controller(); c.state = { ...c.state, phase: 'conquest' };
    c.state.tiles.push({ hex: { q: 99, r: 99 }, terrain: 'forest', owner: null, troops: 0, declined: false });
    const root = document.createElement('div'); const onAction = vi.fn();
    renderGame(root, c.view, mkUI({ onAction }));
    expect(root.textContent).toMatch(/\d+ case\(s\) à prendre/);
    button(root, 'Fin de tour').click();
    expect(onAction).toHaveBeenCalledWith({ type: 'endTurn', player: 'human' });
  });
  it('hors de mon tour : message d’attente et boutons d’échange désactivés', () => {
    const c = controller(); c.state = { ...c.state, current: 1 };
    const root = document.createElement('div');
    renderGame(root, c.view, mkUI());
    expect(root.querySelector('#step-card')!.textContent).toContain('joue son tour');
    expect(button(root, 'Proposer').disabled).toBe(true);
  });
  it('les notices restent visibles même avec un journal long', () => {
    const c = controller(); c.state = { ...c.state, log: Array.from({ length: 30 }, (_, i) => `ligne ${i}`) };
    const root = document.createElement('div');
    renderGame(root, c.view, mkUI({ notices: ["IA refuse l'échange"] }));
    expect(root.textContent).toContain("IA refuse l'échange");
  });
  it('banque et échange sont repliés', () => {
    const root = document.createElement('div');
    renderGame(root, controller().view, mkUI());
    const closed = [...root.querySelectorAll('details')].filter((d) => !d.open).map((d) => d.querySelector('summary')!.textContent).join('|');
    expect(closed).toContain('Banque'); expect(closed).toContain('Échanger avec un voisin');
  });
  it('la légende associe une couleur à chaque joueur et repère le joueur', () => {
    const root = document.createElement('div');
    renderGame(root, controller().view, mkUI());
    const chips = [...root.querySelectorAll('#legend .chip')] as HTMLElement[];
    expect(chips.length).toBe(2);
    expect(chips[0].textContent).toContain('(vous)');
    expect(chips[0].style.getPropertyValue('--c')).not.toBe(chips[1].style.getPropertyValue('--c'));
  });
});

describe('HUD : choix du peuple', () => {
  const drafting = () => new GameController(newGame({ seed: 2, draft: true, players: [{ id: 'human', name: 'Moi', isAI: false }, { id: 'ai0', name: 'IA', isAI: true }] }), 'human');
  it('propose les 3 peuples tirés par le moteur', () => {
    const c = drafting(); const root = document.createElement('div');
    renderGame(root, c.view, mkUI());
    const buttons = [...root.querySelectorAll('button.choice')];
    expect(buttons.length).toBe(3);
    expect(buttons.map((b) => b.id.replace('choose-', ''))).toEqual(c.view.draft!.offers);
    expect(root.textContent).toContain('Choisissez votre peuple');
    expect(root.querySelector('.steps')).toBeNull();
  });
  it('choisir envoie l’action, puis la partie démarre avec des peuples différents', () => {
    const c = drafting(); const root = document.createElement('div'); const onAction = vi.fn();
    renderGame(root, c.view, mkUI({ onAction }));
    (root.querySelector('button.choice') as HTMLButtonElement).click();
    expect(onAction).toHaveBeenCalledWith({ type: 'choosePeople', player: 'human', people: c.view.draft!.offers[0] });
    expect(c.dispatch(onAction.mock.calls[0][0])).toBeNull();
    expect(c.view.phase).toBe('terraform'); // l'IA a choisi automatiquement
    expect(new Set(c.view.players.map((p) => p.peopleId)).size).toBe(2);
  });
});
