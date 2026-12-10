import { fromOffset, hexKey } from '@boardgame/engine';
import type { GameView, Hex, Terrain, TileOption } from '@boardgame/engine';

export const PLAYER_COLORS = ['#1d4ed8', '#c026d3', '#ea580c', '#0f172a'];
export const TERRAIN_COLORS: Record<Terrain, string> = { forest: '#7fc48a', plain: '#ecd27a', hill: '#d79a74', mountain: '#aab4be' };
export const TERRAIN_LABELS: Record<Terrain, string> = { forest: 'Forêt', plain: 'Plaine', hill: 'Colline', mountain: 'Montagne' };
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

export type BoardOptions = {
  onHexClick: (h: Hex) => void;
  selected?: Hex | null;
  /** Cases où le joueur peut agir à l'étape de conquête (vert : prendre, rouge : attaquer). */
  options?: TileOption[];
  /** Emplacements où poser la case piochée. */
  spots?: Hex[];
  /** Grise les cases adverses ou neutres sur lesquelles on ne peut pas agir. */
  greyInactive?: boolean;
};

/** Dessine le plateau borné : grille vide en filigrane, cases posées, emplacements de pose et actions possibles. */
export function renderBoard(svg: SVGSVGElement, view: GameView, o: BoardOptions): void {
  svg.replaceChildren();
  const cells: Hex[] = [];
  for (let row = 0; row < view.rows; row++) for (let col = 0; col < view.cols; col++) cells.push(fromOffset(col, row));
  const px = cells.map((c) => hexToPixel(c, SIZE));
  const minX = Math.min(...px.map((p) => p.x)) - SIZE, maxX = Math.max(...px.map((p) => p.x)) + SIZE;
  const minY = Math.min(...px.map((p) => p.y)) - SIZE, maxY = Math.max(...px.map((p) => p.y)) + SIZE;
  svg.setAttribute('viewBox', `${minX} ${minY} ${maxX - minX} ${maxY - minY}`);

  const opts = new Map((o.options ?? []).map((t) => [hexKey(t.hex), t]));
  const spotKeys = new Set((o.spots ?? []).map(hexKey));
  const tileKeys = new Set(view.tiles.map((t) => hexKey(t.hex)));
  const colorOf = (id: string | null) => {
    const i = view.players.findIndex((p) => p.id === id);
    return i < 0 ? '' : PLAYER_COLORS[i];
  };
  const text = (x: number, y: number, label: string, cls?: string) => {
    const t = document.createElementNS(SVG_NS, 'text');
    t.setAttribute('x', String(x));
    t.setAttribute('y', String(y + 5));
    t.textContent = label;
    if (cls) t.classList.add(cls);
    svg.appendChild(t);
  };

  // Grille vide
  for (const c of cells) {
    if (tileKeys.has(hexKey(c))) continue;
    const { x, y } = hexToPixel(c, SIZE);
    const poly = document.createElementNS(SVG_NS, 'polygon');
    poly.setAttribute('points', corners(x, y, SIZE - 1));
    poly.setAttribute('data-q', String(c.q));
    poly.setAttribute('data-r', String(c.r));
    poly.classList.add(spotKeys.has(hexKey(c)) ? 'spot' : 'ghost');
    if (spotKeys.has(hexKey(c))) {
      poly.addEventListener('click', () => o.onHexClick(c));
    }
    svg.appendChild(poly);
    if (spotKeys.has(hexKey(c))) text(x, y, '+', 'hint');
  }

  // Cases posées
  for (const t of view.tiles) {
    const { x, y } = hexToPixel(t.hex, SIZE);
    if (t.owner) {
      // Cadre épais à la couleur du joueur, sous la case.
      const frame = document.createElementNS(SVG_NS, 'polygon');
      frame.setAttribute('points', corners(x, y, SIZE - 1));
      frame.setAttribute('fill', colorOf(t.owner));
      frame.setAttribute('data-frame-owner', t.owner);
      frame.classList.add('frame');
      svg.appendChild(frame);
    }
    const poly = document.createElementNS(SVG_NS, 'polygon');
    poly.setAttribute('points', corners(x, y, t.owner ? SIZE - 8 : SIZE - 1));
    poly.setAttribute('data-q', String(t.hex.q));
    poly.setAttribute('data-r', String(t.hex.r));
    poly.setAttribute('data-terrain', t.terrain);
    poly.setAttribute('fill', TERRAIN_COLORS[t.terrain]);
    const opt = opts.get(hexKey(t.hex));
    const mine = t.owner === view.me;
    if (t.owner) {
      poly.setAttribute('data-owner', t.owner);
      if (t.declined) poly.setAttribute('fill-opacity', '0.55');
    }
    if (opt) poly.classList.add(opt.kind === 'take' ? 'opt-take' : 'opt-attack', ...(opt.affordable ? [] : ['opt-poor']));
    else if (o.greyInactive && !mine) poly.classList.add('inactive');
    if (o.selected && o.selected.q === t.hex.q && o.selected.r === t.hex.r) poly.classList.add('selected');
    poly.addEventListener('click', () => o.onHexClick(t.hex));
    svg.appendChild(poly);
    const label = t.owner ? String(t.troops) : opt ? `≥${opt.minTroops}` : '';
    if (label) text(x, y, label, t.owner ? undefined : 'hint');
  }
}
