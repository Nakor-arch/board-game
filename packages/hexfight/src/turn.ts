import { MAX_MANA, MAX_ROUNDS } from './config';
import { chooseFirstOffer } from './draft';
import { checkEnd, drawCard, removeDead } from './effects';
import type { Action, GameState, PlayerId, Result } from './types';

export function startTurn(state: GameState): void {
  const p = state.players[state.current];
  p.maxMana = Math.min(MAX_MANA, p.maxMana + 1);
  p.mana = p.maxMana;
  p.heroPowerUsed = false;
  for (const m of p.board) { m.exhausted = false; m.attacked = false; }
  state.phase = 'play';
  drawCard(state, p);
  removeDead(state);
  settle(state);
}

function finishByLimit(state: GameState): void {
  const alive = state.players.filter((p) => p.alive);
  alive.sort((a, b) => b.hp - a.hp || b.board.length - a.board.length || state.players.indexOf(a) - state.players.indexOf(b));
  state.finished = true;
  state.winner = alive[0]?.id ?? null;
  state.log.push(`Limite de ${MAX_ROUNDS} tours atteinte : ${alive[0]?.name ?? 'personne'} l'emporte.`);
}

/** Passe au joueur vivant suivant et démarre son tour. */
export function advanceTurn(state: GameState): void {
  if (state.finished) return;
  const out = state.players[state.current];
  for (const m of out.board) m.bonusAttack = 0;
  const n = state.players.length;
  let k = state.current;
  do { k = (k + 1) % n; } while (!state.players[k].alive);
  if (k <= state.current) state.round += 1;
  if (state.round > MAX_ROUNDS) { finishByLimit(state); return; }
  state.current = k;
  startTurn(state);
}

/** Si le joueur courant a été éliminé, le tour passe au suivant. */
export function settle(state: GameState): void {
  if (!state.finished && !state.players[state.current].alive) advanceTurn(state);
}

export function nextStep(state: GameState, a: Extract<Action, { type: 'nextStep' | 'timeout' }>): Result {
  void a;
  if (state.phase === 'play') state.phase = 'combat';
  else advanceTurn(state);
  checkEnd(state);
  return { ok: true, state };
}

export function winnerOf(state: GameState): PlayerId | null {
  return state.winner;
}

export function timeout(state: GameState, a: Extract<Action, { type: 'timeout' }>): Result {
  if (state.phase === 'draft') return chooseFirstOffer(state, a.player);
  return nextStep(state, a);
}
