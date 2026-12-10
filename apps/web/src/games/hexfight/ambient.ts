import { nextRandom } from '@boardgame/shared';
import type { PeopleId } from '@boardgame/shared';
import { h } from '../../dom';
import { TABLE_ART } from './tableLayout';
import type { Sector } from './tableLayout';

/** Réglage unique : 1 = normal, 0.5 = moitié moins de particules, 0 = ambiance coupée. */
export const AMBIENT_DENSITY = 1;
/** Particules par secteur de 120° à densité 1 (proportionnel à la largeur du secteur). */
const BASE_COUNT = 16;

type Motion = { size: [number, number]; dx: [number, number]; dy: [number, number]; rot: [number, number]; dur: [number, number] };
/** Mouvement des particules par peuple (px ; durées en secondes). La forme est dans le CSS (`.hf-p` par `data-people`). */
export const AMBIENT: Record<PeopleId, Motion> = {
  sylvains: { size: [10, 16], dx: [-45, 45], dy: [50, 95], rot: [-220, 220], dur: [9, 14] },     // feuilles qui tombent
  fermiers: { size: [4, 7], dx: [30, 70], dy: [-50, -20], rot: [0, 0], dur: [8, 12] },           // grains portés par le vent
  nains: { size: [3, 5], dx: [-14, 14], dy: [-110, -60], rot: [0, 0], dur: [2.2, 4] },           // étincelles de forge
  nomades: { size: [3, 5], dx: [120, 220], dy: [-14, 14], rot: [0, 0], dur: [6, 10] },           // poussière de sable
  marchands: { size: [8, 12], dx: [0, 0], dy: [0, 0], rot: [0, 0], dur: [2.5, 4.5] },           // scintillement de pièces
  orques: { size: [4, 8], dx: [-25, 25], dy: [-90, -40], rot: [0, 0], dur: [4, 7] },             // braises
};

export type Particle = { left: number; top: number; size: number; dx: number; dy: number; rot: number; durMs: number; offsetMs: number };

const hash = (s: string): number => [...s].reduce((a, c) => (Math.imul(a, 31) + c.charCodeAt(0)) >>> 0, 7);

/** Particules d'un secteur : positions déterministes (même rendu à chaque redessin), toutes dans le disque du dessus. */
export function particlesFor(people: PeopleId, sec: Sector, density = AMBIENT_DENSITY): Particle[] {
  const n = Math.round((BASE_COUNT * density * sec.width) / 120);
  const m = AMBIENT[people];
  let seed = hash(`${people}:${sec.pos}`);
  const rnd = (lo: number, hi: number): number => { const [v, s] = nextRandom(seed); seed = s; return lo + v * (hi - lo); };
  const R = (TABLE_ART.surface / TABLE_ART.canvas) * 100; // rayon du dessus en % de la toile
  return Array.from({ length: n }, () => {
    const theta = ((sec.start + rnd(0.1, 0.9) * sec.width) * Math.PI) / 180;
    const r = rnd(0.3, 0.92) * R;
    const durMs = Math.round(rnd(...m.dur) * 1000);
    return {
      left: 50 + r * Math.sin(theta), top: 50 - r * Math.cos(theta),
      size: Math.round(rnd(...m.size)), dx: Math.round(rnd(...m.dx)), dy: Math.round(rnd(...m.dy)), rot: Math.round(rnd(...m.rot)),
      durMs, offsetMs: Math.round(rnd(0, durMs)),
    };
  });
}

/**
 * Couche d'ambiance d'un secteur. Le DOM est reconstruit à chaque changement : la phase de chaque particule
 * est donc calée sur l'horloge (délai négatif) pour que l'animation continue sans à-coup.
 */
export function ambientEl(people: PeopleId, sec: Sector, now: number = performance.now(), density = AMBIENT_DENSITY): HTMLElement {
  return h('div', { class: `hf-ambient ${sec.pos}`, 'data-people': people, style: `--a:${sec.start}deg;--w:${sec.width}deg` },
    ...particlesFor(people, sec, density).map((p) => h('i', {
      class: 'hf-p',
      style: `left:${p.left.toFixed(2)}%;top:${p.top.toFixed(2)}%;--s:${p.size}px;--dx:${p.dx}px;--dy:${p.dy}px;--rot:${p.rot}deg;animation-duration:${p.durMs}ms;animation-delay:-${Math.round((now + p.offsetMs) % p.durMs)}ms`,
    })));
}
