import { hexKey, placementSpots } from './board';
import { currentPlayer } from './ctx';
import type { Handler } from './ctx';
import { nextRandom } from './rng';
import type { GameState, Hex } from './types';

export const pilesEmpty = (s: GameState): boolean => s.piles.every((p) => p.length === 0);

export const drawTile: Handler<{ pile: number }> = (s, a) => {
  if (s.drawn) return 'Posez d\'abord la case piochée';
  const pile = s.piles[a.pile];
  if (!pile) return 'Pile inconnue';
  if (pile.length === 0) return 'Cette pile est vide';
  s.drawn = pile.shift()!;
  s.log.push(`${currentPlayer(s).name} pioche : ${s.drawn}`);
  return null;
};

export const placeTile: Handler<{ to: Hex }> = (s, a) => {
  if (!s.drawn) return 'Piochez d\'abord une case';
  if (!placementSpots(s.tiles, s.cols, s.rows).some((h) => hexKey(h) === hexKey(a.to))) {
    return 'La case doit être libre, dans les limites et toucher une case existante';
  }
  s.tiles.push({ hex: { q: a.to.q, r: a.to.r }, terrain: s.drawn, owner: null, troops: 0, declined: false });
  s.drawn = null;
  s.phase = 'recruit';
  return null;
};

/** Pose la case piochée au hasard (échéance du chrono). */
export function autoPlace(s: GameState): void {
  const spots = placementSpots(s.tiles, s.cols, s.rows);
  if (!s.drawn || spots.length === 0) { s.drawn = null; return; }
  const [v, next] = nextRandom(s.rng);
  s.rng = next;
  placeTile(s, { to: spots[Math.floor(v * spots.length)] });
}
