import type { PeopleId } from '@boardgame/shared';

export type { PeopleId };
export type PlayerId = string;
export type Keyword = 'taunt' | 'charge';
export type Target = { kind: 'hero'; player: PlayerId } | { kind: 'minion'; uid: number };

export type Effect =
  | { kind: 'damage'; amount: number; target: 'enemyAny' | 'allEnemyMinions' }
  | { kind: 'heal'; amount: number; target: 'friendlyAny' }
  | { kind: 'buff'; attack: number; health: number; target: 'friendlyMinion' }
  | { kind: 'draw'; amount: number }
  | { kind: 'armor'; amount: number }
  | { kind: 'summon'; cardId: string; count: number };

export type CardDef = {
  id: string;
  name: string;
  cost: number;
  peopleId: PeopleId | null;
  type: 'minion' | 'spell';
  attack?: number;
  health?: number;
  keywords?: Keyword[];
  battlecry?: Effect;
  effect?: Effect;
  token?: boolean;
};

export type Minion = {
  uid: number; cardId: string; attack: number; health: number; maxHealth: number;
  keywords: Keyword[]; exhausted: boolean; attacked: boolean; bonusAttack: number;
};

export type PlayerState = {
  id: PlayerId; name: string; isAI: boolean; peopleId: PeopleId;
  hp: number; armor: number; mana: number; maxMana: number;
  deck: string[]; hand: string[]; board: Minion[];
  heroPowerUsed: boolean; alive: boolean;
};

export type Phase = 'draft' | 'play' | 'combat';

export type GameState = {
  rng: number; players: PlayerState[]; current: number; round: number; phase: Phase;
  draft: { offers: PeopleId[]; taken: PeopleId[] } | null;
  nextUid: number; finished: boolean; winner: PlayerId | null; log: string[];
};

export type Action =
  | { type: 'choosePeople'; player: PlayerId; peopleId: PeopleId }
  | { type: 'playCard'; player: PlayerId; handIndex: number; target?: Target }
  | { type: 'heroPower'; player: PlayerId; target?: Target; handIndex?: number }
  | { type: 'attack'; player: PlayerId; attacker: number; target: Target }
  | { type: 'nextStep'; player: PlayerId }
  | { type: 'timeout'; player: PlayerId };

export type Result = { ok: true; state: GameState } | { ok: false; error: string };
