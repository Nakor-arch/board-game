import { PEOPLE_IDENTITY, PEOPLE_IDS } from '@boardgame/shared';
import type { Bag, PeopleId, Terrain } from './types';

export { PEOPLE_IDS };

export type PeopleDef = {
  id: PeopleId;
  name: string;
  tagline: string;
  produce: Partial<Record<Terrain, number>>; // ressources par case (défaut 1)
  recruitCost: Bag;
  attackBonus: number;
  defenseBonus: number;
  defenseTerrainBonus: Partial<Record<Terrain, number>>;
  ignoreDefenseOnConquer: Terrain[];
  bankRate: number;
  tradeBonus: boolean;
  jumpExpansion: boolean;
  maxTroopsPerTile: number | null;
  attackerLosesNothingOnWin: boolean;
};

const base = {
  recruitCost: { wood: 1, wheat: 1, stone: 0, iron: 0 } as Bag,
  attackBonus: 0, defenseBonus: 0, defenseTerrainBonus: {}, ignoreDefenseOnConquer: [] as Terrain[],
  bankRate: 4, tradeBonus: false, jumpExpansion: false, maxTroopsPerTile: null as number | null,
  attackerLosesNothingOnWin: false, produce: {},
};

export const PEOPLES: Record<PeopleId, PeopleDef> = {
  sylvains: { ...base, id: 'sylvains', name: PEOPLE_IDENTITY.sylvains.name, tagline: 'forêts 2 bois, ignorent la défense des forêts ; montagnes stériles',
    produce: { forest: 2, mountain: 0 }, ignoreDefenseOnConquer: ['forest'] },
  fermiers: { ...base, id: 'fermiers', name: PEOPLE_IDENTITY.fermiers.name, tagline: 'plaines 2 blé, troupe à 1 blé ; -1 en attaque',
    produce: { plain: 2 }, recruitCost: { wood: 0, wheat: 1, stone: 0, iron: 0 }, attackBonus: -1 },
  nains: { ...base, id: 'nains', name: PEOPLE_IDENTITY.nains.name, tagline: 'monts et collines ×2, +1 en défense dessus ; troupe +1 fer',
    produce: { mountain: 2, hill: 2 }, defenseTerrainBonus: { mountain: 1, hill: 1 },
    recruitCost: { wood: 1, wheat: 1, stone: 0, iron: 1 } },
  nomades: { ...base, id: 'nomades', name: PEOPLE_IDENTITY.nomades.name, tagline: 'saut de 2 cases une fois par tour ; 3 troupes max par case',
    jumpExpansion: true, maxTroopsPerTile: 3 },
  marchands: { ...base, id: 'marchands', name: PEOPLE_IDENTITY.marchands.name, tagline: 'banque 2 pour 1, +1 ressource par échange ; -1 en défense',
    bankRate: 2, tradeBonus: true, defenseBonus: -1 },
  orques: { ...base, id: 'orques', name: PEOPLE_IDENTITY.orques.name, tagline: '+1 en attaque, vainqueurs sans perte ; troupe +1 blé, banque 5 pour 1',
    attackBonus: 1, attackerLosesNothingOnWin: true, bankRate: 5,
    recruitCost: { wood: 1, wheat: 2, stone: 0, iron: 0 } },
};
