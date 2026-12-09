import { hexDistance, hexKey, neighbors } from './board';
import { canAfford, currentPlayer, playerById, spend } from './ctx';
import type { Handler } from './ctx';
import { PEOPLES } from './peoples';
import { rollDie } from './rng';
import { TERRAIN_DEFENSE } from './types';
import type { GameState, Hex, Tile } from './types';

export function resolveCombat(a: { attackTotalBase: number; defenseTotalBase: number; rng: number }) {
  const [attackRoll, r1] = rollDie(a.rng);
  const [defenseRoll, r2] = rollDie(r1);
  return {
    attackerWins: a.attackTotalBase + attackRoll > a.defenseTotalBase + defenseRoll,
    attackRoll, defenseRoll, rng: r2,
  };
}

const tileOf = (s: GameState, h: Hex): Tile | undefined => s.tiles.find((t) => hexKey(t.hex) === hexKey(h));
const touchesTerritory = (s: GameState, owner: string, h: Hex): boolean =>
  neighbors(h).some((n) => tileOf(s, n)?.owner === owner);

export const expand: Handler<{ to: Hex; troops: number }> = (s, a) => {
  const p = currentPlayer(s);
  const people = PEOPLES[p.peopleId];
  const tile = tileOf(s, a.to);
  if (!tile) return 'Case inexistante';
  if (tile.owner) return 'Case déjà occupée (utilisez une attaque)';
  if (!Number.isInteger(a.troops) || a.troops < 1) return 'Nombre de troupes invalide';
  if (a.troops > p.troopsInReserve) return 'Pas assez de troupes en réserve';
  let jump = false;
  if (!touchesTerritory(s, p.id, a.to)) {
    const within2 = s.tiles.some((t) => t.owner === p.id && hexDistance(t.hex, a.to) <= 2);
    if (!(people.jumpExpansion && !p.jumpUsed && within2)) return 'La case doit toucher votre territoire';
    jump = true;
  }
  const defense = people.ignoreDefenseOnConquer.includes(tile.terrain) ? 0 : TERRAIN_DEFENSE[tile.terrain];
  if (a.troops <= defense) return `Il faut plus de ${defense} troupe(s) pour prendre cette case`;
  if (people.maxTroopsPerTile !== null && a.troops > people.maxTroopsPerTile) return `${people.maxTroopsPerTile} troupes maximum par case`;
  p.troopsInReserve -= a.troops;
  tile.owner = p.id; tile.troops = a.troops; tile.declined = false;
  if (jump) p.jumpUsed = true;
  s.log.push(`${p.name} prend une case`);
  return null;
};

export const attack: Handler<{ target: Hex; troops: number; ironPairs: number }> = (s, a) => {
  const p = currentPlayer(s);
  const tile = tileOf(s, a.target);
  if (!tile || !tile.owner) return 'Aucun adversaire sur cette case';
  if (tile.owner === p.id) return 'Vous ne pouvez pas attaquer votre propre case';
  if (!touchesTerritory(s, p.id, a.target)) return 'La case doit toucher votre territoire';
  if (!Number.isInteger(a.troops) || a.troops < 1) return 'Engagez au moins 1 troupe';
  if (a.troops > p.troopsInReserve) return 'Pas assez de troupes en réserve';
  if (!Number.isInteger(a.ironPairs) || a.ironPairs < 0 || !canAfford(p, { iron: a.ironPairs * 2 })) return 'Fer insuffisant';
  const defender = playerById(s, tile.owner)!;
  const atkPeople = PEOPLES[p.peopleId];
  const defPeople = PEOPLES[defender.peopleId];
  const attackBase = a.troops + atkPeople.attackBonus + a.ironPairs;
  const defenseBase = tile.troops + TERRAIN_DEFENSE[tile.terrain] + defPeople.defenseBonus
    + (defPeople.defenseTerrainBonus[tile.terrain] ?? 0);
  spend(p, { iron: a.ironPairs * 2 });
  p.troopsInReserve -= a.troops;
  const res = resolveCombat({ attackTotalBase: attackBase, defenseTotalBase: defenseBase, rng: s.rng });
  s.rng = res.rng;
  if (res.attackerWins) {
    let left = atkPeople.attackerLosesNothingOnWin ? a.troops : Math.max(1, a.troops - 1);
    if (atkPeople.maxTroopsPerTile !== null) left = Math.min(left, atkPeople.maxTroopsPerTile);
    tile.owner = p.id; tile.troops = left; tile.declined = false;
    s.log.push(`${p.name} attaque ${defender.name} (${res.attackRoll} contre ${res.defenseRoll}) et prend la case`);
  } else {
    tile.troops = Math.max(1, tile.troops - 1);
    s.log.push(`${p.name} attaque ${defender.name} (${res.attackRoll} contre ${res.defenseRoll}) et échoue`);
  }
  return null;
};
