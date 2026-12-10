import type { PeopleId } from '@boardgame/shared';
import type { CardDef, Effect, Keyword } from './types';

const list: CardDef[] = [];
const minion = (id: string, name: string, cost: number, attack: number, health: number, peopleId: PeopleId | null,
  extra: { keywords?: Keyword[]; battlecry?: Effect; token?: boolean } = {}) =>
  list.push({ id, name, cost, attack, health, peopleId, type: 'minion', ...extra });
const spell = (id: string, name: string, cost: number, peopleId: PeopleId | null, effect: Effect) =>
  list.push({ id, name, cost, peopleId, type: 'spell', effect });

// Cartes communes
minion('recrue', 'Recrue', 1, 1, 2, null);
minion('eclaireur', 'Éclaireur', 2, 2, 2, null);
minion('sentinelle', 'Sentinelle', 2, 1, 3, null, { keywords: ['taunt'] });
minion('soldat', 'Soldat', 3, 3, 3, null);
minion('cavalier', 'Cavalier', 4, 4, 2, null, { keywords: ['charge'] });
minion('rempart', 'Rempart', 4, 2, 6, null, { keywords: ['taunt'] });
minion('capitaine', 'Capitaine', 5, 5, 4, null);
minion('colosse', 'Colosse', 6, 6, 7, null);
minion('geant', 'Géant', 7, 8, 8, null);
spell('eclair', 'Éclair', 2, null, { kind: 'damage', amount: 3, target: 'enemyAny' });
spell('bandage', 'Bandage', 1, null, { kind: 'heal', amount: 3, target: 'friendlyAny' });
spell('inspiration', 'Inspiration', 3, null, { kind: 'draw', amount: 2 });
spell('renfort', 'Renfort', 2, null, { kind: 'buff', attack: 2, health: 2, target: 'friendlyMinion' });

// Jeton
minion('rejeton', 'Rejeton', 0, 1, 1, 'sylvains', { token: true });

// Cartes signature
minion('berserker', 'Berserker', 3, 3, 2, 'orques', { keywords: ['charge'] });
spell('hurlement', 'Hurlement', 2, 'orques', { kind: 'buff', attack: 3, health: 0, target: 'friendlyMinion' });
minion('seigneur-orque', 'Seigneur orque', 6, 6, 5, 'orques', { battlecry: { kind: 'damage', amount: 2, target: 'enemyAny' } });
minion('epouvantail', 'Épouvantail', 2, 1, 4, 'fermiers', { keywords: ['taunt'] });
spell('moisson', 'Moisson', 3, 'fermiers', { kind: 'heal', amount: 5, target: 'friendlyAny' });
minion('fermier-geant', 'Fermier géant', 5, 4, 7, 'fermiers', { battlecry: { kind: 'heal', amount: 3, target: 'friendlyAny' } });
minion('forgeron', 'Forgeron', 3, 2, 4, 'nains', { battlecry: { kind: 'armor', amount: 2 } });
minion('garde-de-pierre', 'Garde de pierre', 5, 4, 6, 'nains', { keywords: ['taunt'] });
spell('eboulement', 'Éboulement', 4, 'nains', { kind: 'damage', amount: 3, target: 'allEnemyMinions' });
minion('cavalier-des-dunes', 'Cavalier des dunes', 2, 2, 1, 'nomades', { keywords: ['charge'] });
minion('chamane', 'Chamane', 3, 3, 2, 'nomades', { battlecry: { kind: 'draw', amount: 1 } });
spell('mirage', 'Mirage', 1, 'nomades', { kind: 'draw', amount: 1 });
minion('colporteur', 'Colporteur', 2, 2, 2, 'marchands', { battlecry: { kind: 'draw', amount: 1 } });
minion('negociant', 'Négociant', 4, 3, 4, 'marchands', { battlecry: { kind: 'draw', amount: 1 } });
spell('lingot', 'Lingot', 1, 'marchands', { kind: 'draw', amount: 1 });
minion('dryade', 'Dryade', 2, 1, 3, 'sylvains', { battlecry: { kind: 'summon', cardId: 'rejeton', count: 1 } });
minion('ent', 'Ent', 5, 4, 6, 'sylvains', { keywords: ['taunt'] });
spell('floraison', 'Floraison', 3, 'sylvains', { kind: 'summon', cardId: 'rejeton', count: 2 });

export const CARDS: Record<string, CardDef> = Object.fromEntries(list.map((c) => [c.id, c]));
