export type Resource = 'wood' | 'wheat' | 'stone' | 'iron';
export type Terrain = 'forest' | 'plain' | 'hill' | 'mountain';
export type PlayerId = string;
export type Hex = { q: number; r: number };
export type Bag = Record<Resource, number>;
export type PeopleId = 'sylvains' | 'fermiers' | 'nains' | 'nomades' | 'marchands' | 'orques';

export type Tile = { hex: Hex; terrain: Terrain; owner: PlayerId | null; troops: number; declined: boolean };

export type Phase = 'draft' | 'terraform' | 'recruit' | 'conquest';
export const STEP_SECONDS = 10;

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
  phase: Phase;
  /** Choix des peuples en début de partie : propositions du joueur courant et peuples déjà pris. */
  draft: { offers: PeopleId[]; taken: PeopleId[] } | null;
  /** Case piochée en attente de pose. */
  drawn: Terrain | null;
  /** Piles face cachée ; la case du dessus est en tête. */
  piles: Terrain[][];
  cols: number;
  rows: number;
  pendingTrade: TradeOffer | null;
  finished: boolean;
  log: string[];
};

export const emptyBag = (): Bag => ({ wood: 0, wheat: 0, stone: 0, iron: 0 });
