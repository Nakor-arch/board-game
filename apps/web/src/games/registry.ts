import { mount as mountHexFight } from './hexfight';
import { mount as mountSmallCatan } from './smallcatan';

export type GameEntry = {
  id: string;
  title: string;
  description: string;
  available: boolean;
  mount: (root: HTMLElement) => () => void;
};

export const GAMES: GameEntry[] = [
  {
    id: 'smallcatan', title: 'SmallCatan', available: true, mount: mountSmallCatan,
    description: 'Un plateau hexagonal construit par les joueurs : terraformez, recrutez, conquérez. Solo contre 1 à 3 IA.',
  },
  {
    id: 'hexfight', title: 'HexFight', available: false, mount: mountHexFight,
    description: 'Un jeu de cartes jusqu\'à 4 joueurs avec les mêmes peuples : un deck par peuple, un pouvoir de héros, chacun pour soi.',
  },
];
