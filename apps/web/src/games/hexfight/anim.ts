import type { GameView, Target } from '@boardgame/hexfight';

/** Durées de l'animation (ms). Un seul endroit pour régler le rythme. */
export const PACE = {
  lunge: 380,      // la créature file vers sa cible
  back: 260,       // retour de la créature
  attack: 1100,    // durée totale d'une attaque avant l'action suivante
  playMinion: 1300,
  playSpell: 1300,
  power: 900,
  step: 800,
  draft: 450,
  humanScale: 0.55, // les actions du joueur humain bloquent moins longtemps
} as const;

export type Change = { target: Target; delta: number; dead: boolean };

/** Différences visibles entre deux vues : points de vie/armure perdus ou gagnés, serviteurs détruits. */
export function diffViews(prev: GameView, next: GameView): { changes: Change[]; newMinions: number[] } {
  const changes: Change[] = [];
  const newMinions: number[] = [];
  for (const np of next.players) {
    const pp = prev.players.find((p) => p.id === np.id);
    if (!pp) continue;
    const delta = np.hp + np.armor - (pp.hp + pp.armor);
    if (delta !== 0) changes.push({ target: { kind: 'hero', player: np.id }, delta, dead: false });
    for (const m of np.board) if (!pp.board.some((x) => x.uid === m.uid)) newMinions.push(m.uid);
  }
  for (const pp of prev.players) {
    const np = next.players.find((p) => p.id === pp.id);
    for (const m of pp.board) {
      const after = np?.board.find((x) => x.uid === m.uid);
      if (!after) changes.push({ target: { kind: 'minion', uid: m.uid }, delta: -m.health, dead: true });
      else if (after.health !== m.health) changes.push({ target: { kind: 'minion', uid: m.uid }, delta: after.health - m.health, dead: false });
    }
  }
  return { changes, newMinions };
}

const reduced = (): boolean => typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;

export const keyOf = (t: Target): string => (t.kind === 'hero' ? `h:${t.player}` : `m:${t.uid}`);

export function elementOf(root: ParentNode, t: Target): HTMLElement | null {
  return root.querySelector<HTMLElement>(t.kind === 'hero' ? `.hf-hero[data-player="${t.player}"]` : `.hf-minion[data-uid="${t.uid}"]`);
}

export function centerOf(el: Element): { x: number; y: number } {
  const r = el.getBoundingClientRect();
  return { x: r.left + r.width / 2, y: r.top + r.height / 2 };
}

/** Fait filer l'élément vers le point donné (aller). Renvoie le décalage appliqué. */
export function lunge(el: HTMLElement, to: { x: number; y: number }, ms: number): { dx: number; dy: number } {
  const from = centerOf(el);
  const dx = to.x - from.x, dy = to.y - from.y;
  if (typeof el.animate === 'function' && !reduced()) {
    el.animate([{ transform: 'translate(0,0) scale(1)' }, { transform: `translate(${dx}px,${dy}px) scale(1.25)` }], { duration: ms, easing: 'ease-in', fill: 'forwards' });
  }
  return { dx, dy };
}

/** Retour depuis un décalage vers la position normale. */
export function settleBack(el: HTMLElement, off: { dx: number; dy: number }, ms: number): void {
  if (typeof el.animate === 'function' && !reduced()) {
    el.animate([{ transform: `translate(${off.dx}px,${off.dy}px) scale(1.25)` }, { transform: 'translate(0,0) scale(1)' }], { duration: ms, easing: 'ease-out' });
  }
}

/** Nombre flottant (dégâts rouges, soins verts) ou éclat, à une position d'écran. */
export function floatAt(at: { x: number; y: number }, text: string, kind: 'damage' | 'heal' | 'burst', sink: HTMLElement[]): void {
  const el = document.createElement('div');
  el.className = `hf-float ${kind}`;
  el.textContent = text;
  el.style.left = `${at.x}px`;
  el.style.top = `${at.y}px`;
  document.body.appendChild(el);
  sink.push(el);
  setTimeout(() => el.remove(), 1100);
}
