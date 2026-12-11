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
  shake: 460,       // secousse de l'écran à l'impact
  humanScale: 0.55, // les actions du joueur humain bloquent moins longtemps
} as const;

export type { Change } from '@boardgame/hexfight';
export { diffViews, shakeIntensity, shakeOffsets } from '@boardgame/hexfight';
import { shakeOffsets } from '@boardgame/hexfight';
import type { Change } from '@boardgame/hexfight';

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

/** Images clés d'une secousse (voir shakeOffsets). */
export function shakeFrames(intensity: number, steps = 9): Keyframe[] {
  return shakeOffsets(intensity, steps).map((o, i, a) => (i === 0 || i === a.length - 1 ? { transform: 'translate(0,0)' } : { transform: `translate(${o.x.toFixed(1)}px,${o.y.toFixed(1)}px)` }));
}

/** Fait trembler l'élément (sans effet si le mouvement est réduit ou si l'animation n'est pas disponible). */
export function shake(el: HTMLElement, intensity: number, ms: number = PACE.shake): void {
  if (intensity <= 0 || typeof el.animate !== 'function' || reduced()) return;
  el.animate(shakeFrames(intensity), { duration: ms, easing: 'linear' });
}
