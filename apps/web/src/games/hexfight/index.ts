import { mountEmbed } from './embed';

/** HexFight tourne sous Godot : le site sert l'export Web dans une iframe (voir docs/superpowers/plans/2026-12-11-godot-web.md). */
export function mount(root: HTMLElement): () => void {
  return mountEmbed(root, { base: import.meta.env.BASE_URL });
}
