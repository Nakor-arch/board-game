/** Secteur du plateau rond occupé par un joueur : angles CSS (0° = haut, sens horaire). */
export type Sector = { pos: 'mine' | 'top' | 'left' | 'right'; start: number; width: number };

/**
 * Découpe la table ronde en parts égales selon le nombre de joueurs.
 * Moi toujours en bas ; adversaires : 2 joueurs → haut ; 3 → gauche et droite ; 4 → gauche, haut, droite.
 */
export function sectorsFor(players: number): Sector[] {
  if (players <= 2) return [{ pos: 'mine', start: 90, width: 180 }, { pos: 'top', start: 270, width: 180 }];
  if (players === 3) return [{ pos: 'mine', start: 120, width: 120 }, { pos: 'left', start: 240, width: 120 }, { pos: 'right', start: 0, width: 120 }];
  return [
    { pos: 'mine', start: 135, width: 90 }, { pos: 'left', start: 225, width: 90 },
    { pos: 'top', start: 315, width: 90 }, { pos: 'right', start: 45, width: 90 },
  ];
}

/** Dimensions de la table (voir public/art/table/) : toile 2048 px, bord extérieur r=978, dessus r=900. */
export const TABLE_ART = { canvas: 2048, rimOuter: 978, surface: 900 } as const;
export const TABLE_ART_BASE = '/art/table';
