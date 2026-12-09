import { hexKey } from '@boardgame/engine';
import type { GameView, Hex, Terrain, TileOption } from '@boardgame/engine';

export const PLAYER_COLORS = ['#1d4ed8', '#c026d3', '#ea580c', '#0f172a'];
export const TERRAIN_COLORS: Record<Terrain, string> = { forest: '#7fc48a', plain: '#ecd27a', hill: '#d79a74', mountain: '#aab4be' };
export const TERRAIN_LABELS: Record<Terrain, string> = { forest: 'Forêt', plain: 'Plaine', hill: 'Colline', mountain: 'Montagne' };
const HIDDEN_FILL = '#c9d1d3';
const SVG_NS = 'http://www.w3.org/2000/svg';
const SIZE = 30;

export function hexToPixel(h: Hex, size: number): { x: number; y: number } {
  return { x: size * Math.sqrt(3) * (h.q + h.r / 2) + 0, y: size * 1.5 * h.r + 0 };
}

const corners = (cx: number, cy: number, size: number): string =>
  Array.from({ length: 6 }, (_, i) => {
    const a = (Math.PI / 180) * (60 * i - 30);
    return `${(cx + size * Math.cos(a)).toFixed(2)},${(cy + size * Math.sin(a)).toFixed(2)}`;
  }).join(' ');

/**
 * Dessine le plateau tel que le joueur le voit : cases inconnues grisées avec « ? »,
 * cases explorées atténuées, cases où il peut agir en vert (prendre) ou rouge (attaquer),
 * toutes les autres cases adverses ou neutres grisées.
 */
export function renderBoard(
  svg: SVGSVGElement,
  view: GameView,
  onHexClick: (h: Hex) => void,
  selected: Hex | null = null,
  options: TileOption[] = [],
): void {
  svg.replaceChildren();
  const extent = SIZE * 9;
  svg.setAttribute('viewBox', `${-extent} ${-extent} ${extent * 2} ${extent * 2}`);
  const opts = new Map(options.map((o) => [hexKey(o.hex), o]));
  const colorOf = (id: string | null) => {
    const i = view.players.findIndex((p) => p.id === id);
    return i < 0 ? '' : PLAYER_COLORS[i];
  };
  for (const t of view.tiles) {
    const { x, y } = hexToPixel(t.hex, SIZE);
    const poly = document.createElementNS(SVG_NS, 'polygon');
    poly.setAttribute('points', corners(x, y, SIZE - 1));
    poly.setAttribute('data-q', String(t.hex.q));
    poly.setAttribute('data-r', String(t.hex.r));
    poly.setAttribute('data-known', t.known);
    poly.setAttribute('fill', t.terrain ? TERRAIN_COLORS[t.terrain] : HIDDEN_FILL);
    if (t.terrain) poly.setAttribute('data-terrain', t.terrain);
    const opt = opts.get(hexKey(t.hex));
    const mine = t.owner === view.me;
    if (t.owner) {
      poly.setAttribute('data-owner', t.owner);
      poly.setAttribute('stroke', colorOf(t.owner));
      if (t.declined) poly.setAttribute('fill-opacity', '0.55');
    }
    if (opt) poly.classList.add(opt.kind === 'take' ? 'opt-take' : 'opt-attack', ...(opt.affordable ? [] : ['opt-poor']));
    else if (!mine) poly.classList.add('inactive');
    if (t.known === 'hidden') poly.classList.add('hidden');
    if (selected && selected.q === t.hex.q && selected.r === t.hex.r) poly.classList.add('selected');
    poly.addEventListener('click', () => onHexClick(t.hex));
    svg.appendChild(poly);

    const label = t.owner ? String(t.troops) : opt ? `≥${opt.minTroops}` : t.known === 'hidden' ? '?' : '';
    if (label) {
      const text = document.createElementNS(SVG_NS, 'text');
      text.setAttribute('x', String(x));
      text.setAttribute('y', String(y + 5));
      text.textContent = label;
      if (!t.owner) text.classList.add('hint');
      svg.appendChild(text);
    }
  }
}
