import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { applyAction, viewFor } from '@boardgame/hexfight';
import type { Action, GameState } from '@boardgame/hexfight';
import { PACE, diffViews, shakeFrames, shakeIntensity } from '../../src/games/hexfight/anim';
import { HexFightController, createGame } from '../../src/games/hexfight/controller';
import type { Frame } from '../../src/games/hexfight/controller';
import { renderGame } from '../../src/games/hexfight/hud';
import { Playback } from '../../src/games/hexfight/playback';
import { mk, mkState, v } from './helpers';

const ui = (locked = false) => ({ mode: { kind: 'idle' as const }, error: '', secondsLeft: 15, locked, onAction() {}, onMode() {}, onBlocked() {}, onReplay() {} });
const frame = (s: GameState, a: Action, cardId?: string): { f: Frame; next: GameState } => {
  const r = applyAction(s, a);
  if (!r.ok) throw new Error(r.error);
  return { f: { action: a, player: a.player, state: r.state, cardId }, next: r.state };
};

describe('contrôleur : frames', () => {
  it('chaque action (humaine et IA) est enregistrée, la dernière donne l’état final', () => {
    const c = new HexFightController(createGame({ name: 'Moi', aiCount: 2, seed: 3 }), 'human');
    c.start();
    expect(c.takeFrames()).toEqual([]);
    c.dispatch({ type: 'choosePeople', player: 'human', peopleId: c.view.draft!.offers[0] });
    const frames = c.takeFrames();
    expect(frames[0].action.type).toBe('choosePeople');
    expect(frames.filter((f) => f.action.type === 'choosePeople')).toHaveLength(3);
    expect(frames[frames.length - 1].state).toEqual(c.state);
    expect(c.takeFrames()).toEqual([]);
  });
  it('une carte jouée porte son id, même pour une IA', () => {
    const c = new HexFightController(createGame({ name: 'Moi', aiCount: 1, seed: 4 }), 'human');
    c.start();
    c.dispatch({ type: 'choosePeople', player: 'human', peopleId: c.view.draft!.offers[0] });
    c.takeFrames();
    c.dispatch({ type: 'nextStep', player: 'human' });
    c.dispatch({ type: 'nextStep', player: 'human' });
    const plays = c.takeFrames().filter((f) => f.action.type === 'playCard');
    for (const p of plays) expect(p.cardId).toBeTruthy();
  });
});

describe('diffViews', () => {
  it('dégâts, soins, morts et nouveaux serviteurs', () => {
    const s = mkState(2); s.players[0].board = [mk(1)]; s.players[1].board = [mk(2, 'recrue')];
    const t = structuredClone(s);
    t.players[1].hp -= 3; t.players[0].hp += 0; t.players[1].board = []; t.players[0].board.push(mk(9));
    const d = diffViews(v(s), v(t));
    expect(d.newMinions).toEqual([9]);
    expect(d.changes).toContainEqual({ target: { kind: 'hero', player: 'ai0' }, delta: -3, dead: false });
    expect(d.changes.some((c) => c.target.kind === 'minion' && c.target.uid === 2 && c.dead)).toBe(true);
  });
});

describe('Playback', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => { vi.useRealTimers(); document.body.replaceChildren(); });

  function setup(s: GameState) {
    const root = document.createElement('div');
    document.body.appendChild(root);
    const views: Array<{ fx: unknown; round: number }> = [];
    const onDone = vi.fn();
    const pb: Playback = new Playback({
      root, human: 'human', initial: v(s), onDone,
      render: (view, fx) => { views.push({ fx, round: view.round }); renderGame(root, view, ui(pb.locked), fx); },
    });
    renderGame(root, v(s), ui(), {});
    return { root, pb, views, onDone };
  }

  it('rejoue les frames dans l’ordre avec des pauses, verrouille puis libère', () => {
    const s = mkState(2); s.players[0].hand = ['soldat']; s.players[0].mana = 5;
    const a = frame(s, { type: 'playCard', player: 'human', handIndex: 0 }, 'soldat');
    const b = frame(a.next, { type: 'nextStep', player: 'human' });
    const c = frame(b.next, { type: 'nextStep', player: 'human' });
    const { pb, views, onDone } = setup(s);
    pb.play([a.f, b.f, c.f]);
    expect(pb.locked).toBe(true);
    expect(views).toHaveLength(1);
    vi.advanceTimersByTime(PACE.playMinion);
    expect(views.length).toBeGreaterThanOrEqual(2);
    vi.advanceTimersByTime(20_000);
    expect(pb.locked).toBe(false);
    expect(onDone).toHaveBeenCalledTimes(1);
    expect(pb.view.phase).toBe(c.next.phase);
  });
  it('pose d’un serviteur : fx.summon ; sort : fx.cast', () => {
    const s = mkState(2); s.players[0].hand = ['soldat', 'eclair']; s.players[0].mana = 9;
    const a = frame(s, { type: 'playCard', player: 'human', handIndex: 0 }, 'soldat');
    const b = frame(a.next, { type: 'playCard', player: 'human', handIndex: 0, target: { kind: 'hero', player: 'ai0' } }, 'eclair');
    const { pb, views, root } = setup(s);
    pb.play([a.f, b.f]);
    expect((views[0].fx as { summon: number[] }).summon).toHaveLength(1);
    expect(root.querySelector('.hf-minion.summoning .hf-creature')).not.toBeNull();
    vi.advanceTimersByTime(PACE.playMinion);
    expect((views[1].fx as { cast: string }).cast).toBe('eclair');
    expect(root.querySelector('.hf-cast .hf-card')).not.toBeNull();
    expect(document.body.querySelector('.hf-float.damage')!.textContent).toBe('-3');
  });
  it('attaque : la créature part d’abord, l’état suivant n’apparaît qu’au contact ; nombres flottants', () => {
    const s = mkState(2); s.phase = 'combat'; s.players[0].board = [mk(1, 'soldat')]; s.players[1].board = [mk(2, 'recrue')];
    const a = frame(s, { type: 'attack', player: 'human', attacker: 1, target: { kind: 'minion', uid: 2 } });
    const { pb, views, root } = setup(s);
    pb.play([a.f]);
    expect(views).toHaveLength(0);
    expect(root.querySelector('.hf-minion[data-uid="2"]')).not.toBeNull();
    vi.advanceTimersByTime(PACE.lunge);
    expect(views).toHaveLength(1);
    expect(root.querySelector('.hf-minion[data-uid="2"]')).toBeNull();
    const floats = [...document.body.querySelectorAll('.hf-float')].map((e) => e.textContent);
    expect(floats).toContain('💥');
    expect(floats).toContain('-1');
    vi.advanceTimersByTime(PACE.attack);
    expect(pb.locked).toBe(false);
  });
  it('à l’impact d’une attaque, l’écran tremble ; sans dégât, non', () => {
    const calls: Array<{ cls: string; n: number }> = [];
    const orig = (Element.prototype as { animate?: unknown }).animate;
    (Element.prototype as unknown as { animate: unknown }).animate = function (this: Element, k: Keyframe[]) { calls.push({ cls: this.className, n: k.length }); return {} as Animation; };
    try {
      const s = mkState(2); s.phase = 'combat'; s.players[0].board = [mk(1, 'soldat')]; s.players[1].board = [mk(2, 'recrue')];
      const a = frame(s, { type: 'attack', player: 'human', attacker: 1, target: { kind: 'minion', uid: 2 } });
      const { pb } = setup(s);
      pb.play([a.f]);
      vi.advanceTimersByTime(PACE.lunge);
      expect(calls.some((c) => c.cls.includes('hf-game') && c.n > 5)).toBe(true);
      vi.advanceTimersByTime(PACE.attack);
    } finally { (Element.prototype as unknown as { animate: unknown }).animate = orig; }
  });
  it('cancel : plus aucun rendu', () => {
    const s = mkState(2);
    const a = frame(s, { type: 'nextStep', player: 'human' });
    const b = frame(a.next, { type: 'nextStep', player: 'human' });
    const { pb, views } = setup(s);
    pb.play([a.f, b.f]);
    const n = views.length;
    pb.cancel();
    vi.advanceTimersByTime(30_000);
    expect(views).toHaveLength(n);
    expect(pb.locked).toBe(false);
  });
});

describe('hud : verrouillage', () => {
  it('la classe locked est posée pendant la lecture', () => {
    const root = document.createElement('div');
    renderGame(root, v(mkState(2)), ui(true), {});
    expect(root.querySelector('.hf-game.locked')).not.toBeNull();
  });
});

describe('secousse de l’écran', () => {
  it('intensité : nulle sans dégât, croît avec les dégâts, bornée, plus forte si destruction ou héros touché', () => {
    const dmg = (n: number, kind: 'minion' | 'hero' = 'minion', dead = false) => ({ target: kind === 'hero' ? { kind: 'hero' as const, player: 'ai0' } : { kind: 'minion' as const, uid: 1 }, delta: -n, dead });
    expect(shakeIntensity([])).toBe(0);
    expect(shakeIntensity([{ target: { kind: 'hero', player: 'ai0' }, delta: 3, dead: false }])).toBe(0);
    expect(shakeIntensity([dmg(1)])).toBeLessThan(shakeIntensity([dmg(6)]));
    expect(shakeIntensity([dmg(2)])).toBeLessThan(shakeIntensity([dmg(2, 'minion', true)]));
    expect(shakeIntensity([dmg(2)])).toBeLessThan(shakeIntensity([dmg(2, 'hero')]));
    expect(shakeIntensity([dmg(99, 'hero', true)])).toBe(16);
  });
  it('images clés : part et revient à zéro, amplitude décroissante et bornée', () => {
    const f = shakeFrames(10);
    expect(f[0].transform).toBe('translate(0,0)');
    expect(f[f.length - 1].transform).toBe('translate(0,0)');
    const amp = f.slice(1, -1).map((k) => Math.abs(parseFloat(String(k.transform).slice(10))));
    expect(Math.max(...amp)).toBeLessThanOrEqual(10);
    expect(amp[amp.length - 1]).toBeLessThan(amp[0]);
  });
});
