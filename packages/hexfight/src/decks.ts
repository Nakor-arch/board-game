import type { PeopleId } from '@boardgame/shared';

const CORE = [
  'recrue', 'recrue', 'eclaireur', 'eclaireur', 'sentinelle', 'soldat', 'soldat', 'cavalier', 'rempart',
  'capitaine', 'colosse', 'geant', 'eclair', 'eclair', 'bandage', 'inspiration', 'renfort',
];

const SIGNATURE: Record<PeopleId, string[]> = {
  orques: ['berserker', 'hurlement', 'seigneur-orque'],
  fermiers: ['epouvantail', 'moisson', 'fermier-geant'],
  nains: ['forgeron', 'garde-de-pierre', 'eboulement'],
  nomades: ['cavalier-des-dunes', 'chamane', 'mirage'],
  marchands: ['colporteur', 'negociant', 'lingot'],
  sylvains: ['dryade', 'ent', 'floraison'],
};

export const PEOPLE_DECKS: Record<PeopleId, string[]> = Object.fromEntries(
  (Object.keys(SIGNATURE) as PeopleId[]).map((p) => [p, [...CORE, ...SIGNATURE[p]]]),
) as Record<PeopleId, string[]>;

export function buildDeck(peopleId: PeopleId): string[] {
  return [...PEOPLE_DECKS[peopleId]];
}
