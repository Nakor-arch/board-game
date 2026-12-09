import { applyAction } from './actions';
import type { Action } from './actions';
import { stateFromView } from './fromView';
import type { Hex } from './types';
import type { GameView } from './view';

export type TileOption = { hex: Hex; kind: 'take' | 'attack'; minTroops: number; affordable: boolean };

/** Cases sur lesquelles le joueur peut agir ce tour-ci (réserve de troupes comprise si elle suffit). */
export function tileOptions(view: GameView): TileOption[] {
  if (view.finished || view.players[view.current]?.id !== view.me) return [];
  const real = stateFromView(view);
  const me = real.players[real.current];
  const rich = structuredClone(real);
  rich.players[rich.current].troopsInReserve = 99;
  const out: TileOption[] = [];
  for (const t of view.tiles) {
    if (t.known !== 'visible' || t.owner === me.id) continue;
    if (!t.owner) {
      for (let n = 1; n <= 12; n++) {
        if (applyAction(rich, { type: 'expand', player: me.id, to: t.hex, troops: n }).ok) {
          out.push({ hex: t.hex, kind: 'take', minTroops: n, affordable: n <= me.troopsInReserve });
          break;
        }
      }
    } else if (applyAction(rich, { type: 'attack', player: me.id, target: t.hex, troops: 1, ironPairs: 0 }).ok) {
      out.push({ hex: t.hex, kind: 'attack', minTroops: 1, affordable: me.troopsInReserve >= 1 });
    }
  }
  return out;
}

/** null si l'action est légale pour ce joueur, sinon la raison du refus. */
export function checkAction(view: GameView, action: Action): string | null {
  const r = applyAction(stateFromView(view), action);
  return r.ok ? null : r.error;
}
