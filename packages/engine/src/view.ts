import { hexKey } from './board';
import { visibleKeys } from './vision';
import type { Bag, GameState, Hex, PlayerId, PlayerState, Terrain } from './types';

export type PlayerView = Omit<PlayerState, 'vault'> & { vault?: Bag };
/** Une case vue par un joueur : cachée (rien), explorée (terrain seul) ou visible (tout). */
export type TileView = {
  hex: Hex;
  known: 'visible' | 'explored' | 'hidden';
  terrain: Terrain | null;
  owner: PlayerId | null;
  troops: number;
  declined: boolean;
};
export type GameView = Omit<GameState, 'players' | 'rng' | 'tiles' | 'explored'> & {
  players: PlayerView[];
  tiles: TileView[];
  me: PlayerId;
};

/** État tel que le voit un joueur : coffres adverses et cases inconnues absents. */
export function viewFor(state: GameState, playerId: PlayerId): GameView {
  const { rng: _rng, explored, tiles, players, ...rest } = structuredClone(state);
  void _rng;
  const seen = visibleKeys(state, playerId);
  const known = new Set(explored[playerId] ?? []);
  const trade = rest.pendingTrade;
  const visibleTrade = trade && (trade.from === playerId || trade.to === playerId) ? trade : null;
  return {
    ...rest,
    pendingTrade: visibleTrade,
    me: playerId,
    tiles: tiles.map((t): TileView => {
      const k = hexKey(t.hex);
      if (seen.has(k)) return { hex: t.hex, known: 'visible', terrain: t.terrain, owner: t.owner, troops: t.troops, declined: t.declined };
      if (known.has(k)) return { hex: t.hex, known: 'explored', terrain: t.terrain, owner: null, troops: 0, declined: false };
      return { hex: t.hex, known: 'hidden', terrain: null, owner: null, troops: 0, declined: false };
    }),
    players: players.map((p) => {
      if (p.id === playerId) return p;
      const { vault: _v, ...pub } = p;
      void _v;
      return pub;
    }),
  };
}
