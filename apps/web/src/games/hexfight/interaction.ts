import { CARDS, HERO_POWERS, attackTargets, checkAction } from '@boardgame/hexfight';
import type { GameView, Target } from '@boardgame/hexfight';

export type Analysis =
  | { kind: 'direct' }
  | { kind: 'target'; targets: Target[] }
  | { kind: 'discard'; indexes: number[] }
  | { kind: 'blocked'; reason: string };

export function isMyTurn(view: GameView): boolean {
  return !view.finished && view.phase !== 'draft' && view.players[view.current]?.id === view.me;
}

function candidates(view: GameView): Target[] {
  const out: Target[] = [];
  for (const p of view.players) {
    if (!p.alive) continue;
    out.push({ kind: 'hero', player: p.id });
    for (const m of p.board) out.push({ kind: 'minion', uid: m.uid });
  }
  return out;
}

export function analyzeCard(view: GameView, handIndex: number): Analysis {
  const base = { type: 'playCard', player: view.me, handIndex } as const;
  const reason = checkAction(view, base);
  if (reason === null) return { kind: 'direct' };
  const targets = candidates(view).filter((target) => checkAction(view, { ...base, target }) === null);
  return targets.length > 0 ? { kind: 'target', targets } : { kind: 'blocked', reason };
}

export function analyzeHeroPower(view: GameView): Analysis {
  const me = view.players.find((p) => p.id === view.me)!;
  const base = { type: 'heroPower', player: view.me } as const;
  if (HERO_POWERS[me.peopleId].needs === 'handCard') {
    const indexes = (me.hand ?? []).map((_, i) => i).filter((handIndex) => checkAction(view, { ...base, handIndex }) === null);
    return indexes.length > 0 ? { kind: 'discard', indexes } : { kind: 'blocked', reason: checkAction(view, { ...base, handIndex: 0 }) ?? 'Pouvoir indisponible.' };
  }
  const reason = checkAction(view, base);
  if (reason === null) return { kind: 'direct' };
  const targets = candidates(view).filter((target) => checkAction(view, { ...base, target }) === null);
  return targets.length > 0 ? { kind: 'target', targets } : { kind: 'blocked', reason };
}

export function attackOptions(view: GameView, uid: number): Target[] {
  return attackTargets(view, uid).filter((target) => checkAction(view, { type: 'attack', player: view.me, attacker: uid, target }) === null);
}

export function readyAttackers(view: GameView): number[] {
  if (view.phase !== 'combat' || !isMyTurn(view)) return [];
  const me = view.players.find((p) => p.id === view.me)!;
  return me.board.filter((m) => !m.exhausted && !m.attacked && m.attack + m.bonusAttack > 0 && attackOptions(view, m.uid).length > 0).map((m) => m.uid);
}

/** Texte de la carte à l'index donné de ma main (pour l'affichage). */
export function cardAt(view: GameView, i: number) {
  const me = view.players.find((p) => p.id === view.me)!;
  return CARDS[me.hand?.[i] ?? ''];
}
