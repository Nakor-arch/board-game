import { existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { CARDS } from '../packages/hexfight/src/index';
import { PEOPLE_IDS } from '../packages/shared/src/index';

const root = resolve(import.meta.dirname ?? '.', '../apps/godot/assets/art');
const rows: Array<[string, string]> = [
  ...Object.keys(CARDS).map((id): [string, string] => [`cards/${id}.webp`, CARDS[id].name + (CARDS[id].token ? ' (jeton)' : '')]),
  ...Object.keys(CARDS).filter((id) => CARDS[id].type === 'minion').map((id): [string, string] => [`creatures/${id}.webp`, `créature (détourée) ${CARDS[id].name}`]),
  ...PEOPLE_IDS.map((id): [string, string] => [`peoples/${id}.webp`, `portrait ${id}`]),
  ...PEOPLE_IDS.map((id): [string, string] => [`tables/${id}.webp`, `texture de table ${id}`]),
  ...['surface', 'rim', 'shadow', 'room'].map((f): [string, string] => [`table/${f}.webp`, `table ronde : ${f}`]),
  ['card-back.webp', 'dos de carte'],
];
const missing = rows.filter(([f]) => !existsSync(resolve(root, f)));
console.log(`Illustrations : ${rows.length - missing.length}/${rows.length} présentes dans apps/godot/assets/art/`);
for (const [f, label] of missing) console.log(`  manquante : ${f}  — ${label}`);
