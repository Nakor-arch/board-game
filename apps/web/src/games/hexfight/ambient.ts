import type { PeopleId } from '@boardgame/shared';
import { h } from '../../dom';
import type { Sector } from '@boardgame/hexfight';

export { AMBIENT, AMBIENT_DENSITY, particlesFor } from '@boardgame/hexfight';
export type { Particle } from '@boardgame/hexfight';
import { AMBIENT_DENSITY, particlesFor } from '@boardgame/hexfight';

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
