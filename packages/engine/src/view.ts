import type { Bag, GameState, PlayerId, PlayerState } from './types';

export type PlayerView = Omit<PlayerState, 'vault'> & { vault?: Bag };
/** Le plateau est public ; restent cachés : les coffres adverses, le contenu des piles et le hasard. */
export type GameView = Omit<GameState, 'players' | 'rng' | 'piles'> & {
  players: PlayerView[];
  pileSizes: number[];
  me: PlayerId;
};

export function viewFor(state: GameState, playerId: PlayerId): GameView {
  const { rng: _rng, piles, players, ...rest } = structuredClone(state);
  void _rng;
  const trade = rest.pendingTrade;
  const visibleTrade = trade && (trade.from === playerId || trade.to === playerId) ? trade : null;
  return {
    ...rest,
    pendingTrade: visibleTrade,
    draft: rest.draft ? { taken: rest.draft.taken, offers: state.players[state.current]?.id === playerId ? rest.draft.offers : [] } : null,
    me: playerId,
    pileSizes: piles.map((p) => p.length),
    players: players.map((p) => {
      if (p.id === playerId) return p;
      const { vault: _v, ...pub } = p;
      void _v;
      return pub;
    }),
  };
}
