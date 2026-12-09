import type { Bag, GameState, PlayerId, PlayerState } from './types';

export type PlayerView = Omit<PlayerState, 'vault'> & { vault?: Bag };
export type GameView = Omit<GameState, 'players' | 'rng'> & { players: PlayerView[]; me: PlayerId };

/** État tel que le voit un joueur : le coffre des autres est absent. */
export function viewFor(state: GameState, playerId: PlayerId): GameView {
  const { rng: _rng, players, ...rest } = structuredClone(state);
  void _rng;
  const trade = rest.pendingTrade;
  const visibleTrade = trade && (trade.from === playerId || trade.to === playerId) ? trade : null;
  return {
    ...rest,
    pendingTrade: visibleTrade,
    me: playerId,
    players: players.map((p) => {
      if (p.id === playerId) return p;
      const { vault: _v, ...pub } = p;
      void _v;
      return pub;
    }),
  };
}
