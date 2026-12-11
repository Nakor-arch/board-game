import { describe, it, expect } from 'vitest';
import { canonical, fnv1a } from '../../../scripts/canonical';
import { GAME_COUNTS, GAME_SEEDS, generate } from '../../../scripts/golden';

describe('encodage canonique', () => {
  it('clés triées, entiers, échappements, UTF-8', () => {
    expect(canonical({ b: 1, a: [2, 'x'] })).toBe('{"a":[2,"x"],"b":1}');
    expect(canonical({ a: undefined, b: 1 })).toBe('{"b":1}');
    expect(canonical('a"b\n\u0001’é')).toBe('"a\\"b\\n\\u0001’é"');
    expect(canonical(0.5)).toBe('0.5');
    expect(canonical(null)).toBe('null');
  });
  it('empreinte FNV-1a', () => {
    expect(fnv1a('a')).toBe('e40c292c');
    expect(fnv1a('')).toBe('811c9dc5');
  });
});

describe('parties de référence', () => {
  const files = generate();
  const games = Object.entries(files).filter(([k]) => k.startsWith('games/')).map(([k, v]) => [k, JSON.parse(v)] as const);

  it('déterministe : une deuxième génération est identique octet pour octet', () => {
    expect(generate()).toEqual(files);
  });
  it('48 parties de l’IA + 2 parties passives, toutes terminées avec un vainqueur', () => {
    expect(games).toHaveLength(GAME_COUNTS.length * GAME_SEEDS.length * 2 + 2);
    for (const [k, g] of games) {
      expect(g.final.finished, k).toBe(true);
      expect(g.final.winner, k).not.toBeNull();
      for (const s of g.steps) expect(s.checkError, k).toBeNull();
    }
  });
  it('seules les parties « full » portent les états complets', () => {
    const full = games.filter(([, g]) => g.full);
    expect(full).toHaveLength(GAME_COUNTS.length);
    for (const [, g] of games) for (const s of g.steps) expect('stateAfter' in s).toBe(g.full);
  });
  it('un pas sur sept porte des refus ; les actions fixes illégales sont refusées avec leur message', () => {
    for (const [k, g] of games) {
      g.steps.forEach((s: { refusals?: Array<{ ok: boolean; error?: string }> }, i: number) => {
        expect(!!s.refusals, `${k}#${i}`).toBe(i % 7 === 0);
      });
    }
    const [, g] = games[0];
    const r = g.steps[0].refusals as Array<{ ok: boolean; error?: string; action: { handIndex?: number } }>;
    const out = r.find((x) => x.action.handIndex === 99)!;
    expect(out.ok).toBe(false);
    expect(out.error).toBe('Carte introuvable dans votre main.');
    expect(r.some((x) => x.action.handIndex === 0.5 && !x.ok)).toBe(true);
  });
  it('le corpus couvre les cas limites : fatigue, main pleine, plateau plein, limite de manches, éliminations à 4 joueurs', () => {
    const covered = (key: string, filter: (k: string) => boolean = () => true) => games.some(([k, g]) => filter(k) && g.coverage[key]);
    for (const key of ['fatigue', 'handFull', 'boardFull', 'roundLimit']) expect(covered(key), key).toBe(true);
    expect(covered('eliminated', (k) => k.includes('/4p-')), 'éliminations à 4 joueurs').toBe(true);
  });
  it('actions mal formées : cas fabriqués, dont des refus et des acceptations', () => {
    const m = JSON.parse(files['malformed.json']) as Array<{ ok: boolean; error?: string }>;
    expect(m.length).toBeGreaterThan(15);
    expect(m.some((x) => x.ok)).toBe(true);
    expect(m.some((x) => !x.ok && x.error === 'La cible doit être un serviteur adverse.')).toBe(true);
  });
  it('calculs visuels : secteurs, particules, secousses et différences de vues', () => {
    const v = JSON.parse(files['visual.json']) as { sectors: Record<string, unknown[]>; particles: Record<string, unknown[]>; shakes: unknown[]; intensities: Array<{ value: number }> };
    expect(Object.keys(v.sectors)).toEqual(['2', '3', '4']);
    expect(Object.keys(v.particles)).toHaveLength((2 + 3 + 4) * 6);
    expect(v.particles['4:orques:top']).toHaveLength(12);
    expect(v.intensities[0].value).toBe(0);
    expect(Math.max(...v.intensities.map((i) => i.value))).toBeLessThanOrEqual(16);
    const steps = ['2p', '3p', '4p'].flatMap((k) => (JSON.parse(files[`games/${k}-2-draft.json`]) as { steps: Array<{ diff: { changes: Array<{ dead: boolean; delta: number }> } }> }).steps);
    expect(steps.every((s) => s.diff !== undefined)).toBe(true);
    expect(steps.some((s) => s.diff.changes.some((c) => c.dead))).toBe(true);
    expect(steps.some((s) => s.diff.changes.some((c) => c.delta > 0))).toBe(true);
  });
  it('taille totale sous 8 Mo', () => {
    const total = Object.values(files).reduce((a, c) => a + c.length, 0);
    expect(total).toBeLessThan(8_000_000);
  });
  it('données statiques et vecteurs de canonique présents', () => {
    const st = JSON.parse(files['static.json']);
    expect(st.cards.length).toBeGreaterThan(30);
    expect(st.rng).toHaveLength(10);
    expect(Object.keys(st.cardTexts)).toHaveLength(st.cards.length);
    expect(st.cardTexts.eclair).toMatch(/3 dégâts/);
    const v = JSON.parse(files['canonical-vectors.json']);
    expect(v.length).toBeGreaterThan(15);
    for (const x of v) expect(x.fnv).toBe(fnv1a(x.canonical));
  });
});
