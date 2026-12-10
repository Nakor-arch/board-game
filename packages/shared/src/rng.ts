/** mulberry32 : renvoie une valeur dans [0,1) et le seed suivant. */
export function nextRandom(seed: number): [number, number] {
  const s = (seed + 0x6d2b79f5) >>> 0;
  let t = s;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return [((t ^ (t >>> 14)) >>> 0) / 4294967296, s];
}

export function rollDie(seed: number): [1 | 2 | 3 | 4 | 5 | 6, number] {
  const [v, s] = nextRandom(seed);
  return [(Math.floor(v * 6) + 1) as 1 | 2 | 3 | 4 | 5 | 6, s];
}
