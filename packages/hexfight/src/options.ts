import { applyAction } from './actions';
import { stateFromView } from './fromView';
import type { GameView } from './view';
import type { Action, Target } from './types';

/** null si l'action est légale, sinon la raison du refus. Ne modifie pas la vue. */
export function checkAction(view: GameView, action: Action): string | null {
  const res = applyAction(stateFromView(view), action);
  return res.ok ? null : res.error;
}

/** Cibles légales pour un serviteur de `view.me` (Provocation respectée). */
export function attackTargets(view: GameView, attackerUid: number): Target[] {
  const out: Target[] = [];
  for (const p of view.players) {
    if (p.id === view.me || !p.alive) continue;
    const taunts = p.board.filter((m) => m.keywords.includes('taunt'));
    if (taunts.length > 0) { for (const m of taunts) out.push({ kind: 'minion', uid: m.uid }); continue; }
    out.push({ kind: 'hero', player: p.id });
    for (const m of p.board) out.push({ kind: 'minion', uid: m.uid });
  }
  void attackerUid;
  return out;
}
