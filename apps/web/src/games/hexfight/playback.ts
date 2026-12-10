import { viewFor } from '@boardgame/hexfight';
import type { GameView, Target } from '@boardgame/hexfight';
import { PACE, centerOf, diffViews, elementOf, floatAt, keyOf, lunge, settleBack, shake, shakeIntensity } from './anim';
import type { Frame } from './controller';

export type FX = { summon?: number[]; cast?: string };

export class Playback {
  locked = false;
  private queue: Frame[] = [];
  private shown: GameView;
  private timers: ReturnType<typeof setTimeout>[] = [];
  private floats: HTMLElement[] = [];
  private dead = false;

  constructor(private o: { root: HTMLElement; human: string; initial: GameView; render: (view: GameView, fx: FX) => void; onDone: () => void }) {
    this.shown = o.initial;
  }

  get view(): GameView { return this.shown; }

  /** Met à jour la vue affichée quand l'extérieur redessine hors lecture (début de partie, rejouer). */
  setShown(view: GameView): void { this.shown = view; }

  play(frames: Frame[]): void {
    if (this.dead || frames.length === 0) return;
    this.queue.push(...frames);
    if (!this.locked) { this.locked = true; this.next(); }
  }

  cancel(): void {
    this.dead = true;
    this.locked = false;
    this.queue = [];
    for (const t of this.timers) clearTimeout(t);
    for (const f of this.floats) f.remove();
  }

  private wait(ms: number, fn: () => void): void {
    const t = setTimeout(() => { if (!this.dead) fn(); }, ms);
    this.timers.push(t);
  }

  private next(): void {
    const frame = this.queue.shift();
    if (!frame) { this.locked = false; this.o.render(this.shown, {}); this.o.onDone(); return; }
    const prev = this.shown;
    const view = viewFor(frame.state, this.o.human);
    const scale = frame.player === this.o.human ? PACE.humanScale : 1;
    const after = (ms: number) => this.wait(ms * scale, () => this.next());
    const a = frame.action;

    if (a.type === 'attack') {
      const att = elementOf(this.o.root, { kind: 'minion', uid: a.attacker })?.querySelector<HTMLElement>('.hf-creature') ?? null;
      const tgtEl = elementOf(this.o.root, a.target);
      const off = att && tgtEl ? lunge(att, centerOf(tgtEl), PACE.lunge) : null;
      const rects = this.rects(prev);
      this.wait(PACE.lunge, () => {
        this.show(view, {}, prev, rects);
        if (off) {
          const back = elementOf(this.o.root, { kind: 'minion', uid: a.attacker })?.querySelector<HTMLElement>('.hf-creature');
          if (back) settleBack(back, off, PACE.back);
        }
        this.wait((PACE.attack - PACE.lunge) * scale, () => this.next());
      });
      return;
    }
    const rects = this.rects(prev);
    if (a.type === 'playCard') {
      const { newMinions } = diffViews(prev, view);
      const fx: FX = newMinions.length > 0 ? { summon: newMinions } : { cast: frame.cardId };
      this.show(view, fx, prev, rects);
      after(newMinions.length > 0 ? PACE.playMinion : PACE.playSpell);
      return;
    }
    this.show(view, {}, prev, rects);
    after(a.type === 'heroPower' ? PACE.power : a.type === 'choosePeople' ? PACE.draft : PACE.step);
  }

  private rects(view: GameView): Map<string, { x: number; y: number }> {
    const out = new Map<string, { x: number; y: number }>();
    for (const p of view.players) {
      const h = elementOf(this.o.root, { kind: 'hero', player: p.id });
      if (h) out.set(keyOf({ kind: 'hero', player: p.id }), centerOf(h));
      for (const m of p.board) {
        const el = elementOf(this.o.root, { kind: 'minion', uid: m.uid });
        if (el) out.set(keyOf({ kind: 'minion', uid: m.uid }), centerOf(el));
      }
    }
    return out;
  }

  private show(view: GameView, fx: FX, prev: GameView, rects: Map<string, { x: number; y: number }>): void {
    this.shown = view;
    this.o.render(view, fx);
    const { changes } = diffViews(prev, view);
    const game = this.o.root.querySelector<HTMLElement>('.hf-game');
    if (game) shake(game, shakeIntensity(changes));
    for (const c of changes) {
      const at = rects.get(keyOf(c.target)) ?? (elementOf(this.o.root, c.target) ? centerOf(elementOf(this.o.root, c.target)!) : null);
      if (!at) continue;
      if (c.dead) floatAt(at, '💥', 'burst', this.floats);
      else floatAt(at, c.delta > 0 ? `+${c.delta}` : `${c.delta}`, c.delta > 0 ? 'heal' : 'damage', this.floats);
    }
  }
}

export type { Target };
