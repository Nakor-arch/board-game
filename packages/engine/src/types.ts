export type Resource = 'wood' | 'wheat' | 'stone' | 'iron';
export type Terrain = 'forest' | 'plain' | 'hill' | 'mountain';
export type PlayerId = string;
export type Hex = { q: number; r: number };
export type Bag = Record<Resource, number>;
export type PeopleId = 'sylvains' | 'fermiers' | 'nains' | 'nomades' | 'marchands' | 'orques';

export type Tile = { hex: Hex; terrain: Terrain; owner: PlayerId | null; troops: number; declined: boolean };

export type Difficulty = 'easy' | 'normal' | 'fast' | 'hardcore';
export const TURN_SECONDS: Record<Difficulty, number> = { easy: 45, normal: 30, fast: 20, hardcore: 10 };

export const RESOURCES: Resource[] = ['wood', 'wheat', 'stone', 'iron'];
export const TERRAIN_RESOURCE: Record<Terrain, Resource> = { forest: 'wood', plain: 'wheat', hill: 'stone', mountain: 'iron' };
export const TERRAIN_DEFENSE: Record<Terrain, number> = { forest: 1, plain: 0, hill: 1, mountain: 2 };
export const VAULT_CAPACITY = 6;
export const MAX_ROUNDS = 12;

export type PlayerState = {
  id: PlayerId;
  name: string;
  isAI: boolean;
  peopleId: PeopleId;
  declinedCount: number;
  reserve: Bag;
  vault: Bag;
  troopsInReserve: number;
  usedDeclineThisTurn: boolean;
  jumpUsed: boolean;
};

export type TradeOffer = { from: PlayerId; to: PlayerId; give: Partial<Bag>; get: Partial<Bag> };

export type GameState = {
  rng: number;
  tiles: Tile[];
  players: PlayerState[];
  round: number;
  maxRounds: number;
  current: number;
  difficulty: Difficulty;
  pendingTrade: TradeOffer | null;
  finished: boolean;
  log: string[];
  /** Cases déjà découvertes par chaque joueur (clés "q,r"). */
  explored: Record<PlayerId, string[]>;
};

export const emptyBag = (): Bag => ({ wood: 0, wheat: 0, stone: 0, iron: 0 });
