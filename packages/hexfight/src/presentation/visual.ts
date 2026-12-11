import type { GameView } from '../view';
import type { Target } from '../types';
import { nextRandom } from '@boardgame/shared';
import type { PeopleId } from '@boardgame/shared';

/** Secteur du plateau rond occupé par un joueur : angles CSS (0° = haut, sens horaire). */
export type Sector = { pos: 'mine' | 'top' | 'left' | 'right'; start: number; width: number };

/**
 * Découpe la table ronde en parts égales selon le nombre de joueurs.
 * Moi toujours en bas ; adversaires : 2 joueurs → haut ; 3 → gauche et droite ; 4 → gauche, haut, droite.
 */
export function sectorsFor(players: number): Sector[] {
  if (players <= 2) return [{ pos: 'mine', start: 90, width: 180 }, { pos: 'top', start: 270, width: 180 }];
  if (players === 3) return [{ pos: 'mine', start: 120, width: 120 }, { pos: 'left', start: 240, width: 120 }, { pos: 'right', start: 0, width: 120 }];
  return [
    { pos: 'mine', start: 135, width: 90 }, { pos: 'left', start: 225, width: 90 },
    { pos: 'top', start: 315, width: 90 }, { pos: 'right', start: 45, width: 90 },
  ];
}

/** Dimensions de la table (voir apps/godot/assets/art/table/) : toile 2048 px, bord extérieur r=978, dessus r=900. */
export const TABLE_ART = { canvas: 2048, rimOuter: 978, surface: 900 } as const;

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

/** Intensité (px) de la secousse : plus les dégâts sont forts, plus l'écran tremble ; une destruction ajoute de la force. */
export function shakeIntensity(changes: Change[]): number {
  const hurt = changes.filter((c) => c.delta < 0);
  if (hurt.length === 0) return 0;
  const dmg = Math.max(...hurt.map((c) => (c.dead ? Math.max(-c.delta, 3) : -c.delta)));
  const heroHit = hurt.some((c) => c.target.kind === 'hero');
  return Math.min(16, 4 + dmg * 1.4 + (hurt.some((c) => c.dead) ? 3 : 0) + (heroHit ? 2 : 0));
}

/** Décalages (px) d'une secousse : va-et-vient décroissant, part et revient à zéro. */
export function shakeOffsets(intensity: number, steps = 9): Array<{ x: number; y: number }> {
  const f = [{ x: 0, y: 0 }];
  for (let i = 1; i <= steps; i++) {
    const k = 1 - i / (steps + 1);
    const sx = i % 2 ? 1 : -1, sy = i % 3 === 0 ? -1 : 1;
    f.push({ x: sx * intensity * k, y: sy * intensity * 0.6 * k * (i % 2 ? -1 : 1) });
  }
  f.push({ x: 0, y: 0 });
  return f;
}


/** Réglage unique : 1 = normal, 0.5 = moitié moins de particules, 0 = ambiance coupée. */
export const AMBIENT_DENSITY = 1;
/** Particules par secteur de 120° à densité 1 (proportionnel à la largeur du secteur). */
const BASE_COUNT = 16;

type Motion = { size: [number, number]; dx: [number, number]; dy: [number, number]; rot: [number, number]; dur: [number, number] };
/** Mouvement des particules par peuple (px ; durées en secondes). La forme est dessinée par apps/godot/ui/ambient.gd. */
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

