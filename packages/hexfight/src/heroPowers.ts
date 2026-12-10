import type { PeopleId } from '@boardgame/shared';

export type HeroPowerNeeds = 'none' | 'friendlyMinion' | 'friendlyAny' | 'handCard';
export type HeroPowerDef = { name: string; needs: HeroPowerNeeds; description: string };

export const HERO_POWERS: Record<PeopleId, HeroPowerDef> = {
  orques: { name: 'Rage', needs: 'friendlyMinion', description: '+1 attaque à un serviteur allié jusqu’à la fin du tour' },
  fermiers: { name: 'Soin', needs: 'friendlyAny', description: 'Soigne 2 points de vie à un héros ou serviteur allié' },
  nains: { name: 'Bouclier de pierre', needs: 'none', description: '+2 armure' },
  nomades: { name: 'Saut', needs: 'friendlyMinion', description: 'Un serviteur allié peut attaquer ce tour même invoqué' },
  marchands: { name: 'Troc', needs: 'handCard', description: 'Défausse une carte, pioche une carte' },
  sylvains: { name: 'Pousse', needs: 'none', description: 'Invoque un Rejeton 1/1' },
};
