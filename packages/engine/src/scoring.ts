import { bagTotal } from './economy';
import type { GameState, PlayerId } from './types';

export function computeScores(state: GameState): { playerId: PlayerId; score: number; tiles: number }[] {
  return state.players.map((p) => {
    const tiles = state.tiles.filter((t) => t.owner === p.id).length;
    const stock = Math.floor((bagTotal(p.reserve) + bagTotal(p.vault)) / 4);
    return { playerId: p.id, tiles, score: tiles + stock + 2 * Math.min(p.declinedCount, 3) };
  });
}

export function winnerOf(state: GameState): PlayerId {
  const ranked = [...computeScores(state)].sort((a, b) => b.score - a.score || b.tiles - a.tiles);
  return ranked[0].playerId;
}
