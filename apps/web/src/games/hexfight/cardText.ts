import { CARDS } from '@boardgame/hexfight';
import type { CardDef, Effect } from '@boardgame/hexfight';

export function describeEffect(e: Effect): string {
  switch (e.kind) {
    case 'damage': return e.target === 'allEnemyMinions' ? `Inflige ${e.amount} dégâts à tous les serviteurs adverses` : `Inflige ${e.amount} dégâts à un adversaire`;
    case 'heal': return `Soigne ${e.amount}`;
    case 'buff': return `+${e.attack}/+${e.health} à un serviteur allié`;
    case 'draw': return e.amount > 1 ? `Pioche ${e.amount} cartes` : 'Pioche 1 carte';
    case 'armor': return `+${e.amount} armure`;
    case 'summon': return `Invoque ${e.count} ${CARDS[e.cardId]?.name ?? e.cardId}`;
  }
}

export function describeCard(c: CardDef): string {
  const parts: string[] = [];
  if (c.keywords?.includes('taunt')) parts.push('Provocation');
  if (c.keywords?.includes('charge')) parts.push('Charge');
  if (c.battlecry) parts.push(`Cri de guerre : ${describeEffect(c.battlecry)}`);
  if (c.effect) parts.push(describeEffect(c.effect));
  return parts.join(' · ');
}
