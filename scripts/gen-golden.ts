import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { generate } from './golden';

const root = resolve(import.meta.dirname ?? '.', '../apps/godot/test/golden');
rmSync(root, { recursive: true, force: true });
const files = generate();
let bytes = 0;
for (const [name, content] of Object.entries(files)) {
  const p = resolve(root, name);
  mkdirSync(dirname(p), { recursive: true });
  writeFileSync(p, content);
  bytes += content.length;
}
console.log(`${Object.keys(files).length} fichiers, ${(bytes / 1e6).toFixed(2)} Mo dans apps/godot/test/golden/`);
