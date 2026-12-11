import { PEOPLE_IDENTITY, PEOPLE_IDS, drawOffers, nextRandom } from '../packages/shared/src/index';
import {
  CARDS, DECK_SIZE, FATIGUE_DAMAGE, HERO_HP, HERO_POWERS, HERO_POWER_COST, MAX_BOARD, MAX_HAND, MAX_MANA, MAX_ROUNDS, PEOPLE_DECKS, START_HAND, STEP_SECONDS,
  applyAction, attackTargets, checkAction, chooseAction, newGame, viewFor,
} from '../packages/hexfight/src/index';
import type { Action, GameState } from '../packages/hexfight/src/index';
import { canonical, fnv1a, hashOf } from './canonical';
import { analyzeCard, analyzeHeroPower, readyAttackers } from '../apps/web/src/games/hexfight/interaction';
import { diffViews, shakeIntensity, shakeOffsets } from '../apps/web/src/games/hexfight/anim';
import { particlesFor } from '../apps/web/src/games/hexfight/ambient';
import { sectorsFor } from '../apps/web/src/games/hexfight/tableLayout';
import { describeCard } from '../apps/web/src/games/hexfight/cardText';

/** Parties de référence pour la parité du port GDScript (voir docs/superpowers/plans/2026-12-11-godot-moteur.md). */

const U32 = 4294967296;

function staticData(): unknown {
  const seeds = [0, 1, 2, 3, 42, 1234567, 2147483647, 2147483648, 4294967295, 3735928559];
  const rng = seeds.map((seed) => {
    const steps: Array<{ u32: number; next: number }> = [];
    let s = seed;
    for (let i = 0; i < 10; i++) { const [v, next] = nextRandom(s); steps.push({ u32: Math.round(v * U32), next }); s = next; }
    return { seed, steps };
  });
  const takens: string[][] = [[], ['orques'], ['orques', 'nains'], ['orques', 'nains', 'sylvains'], ['orques', 'nains', 'sylvains', 'fermiers'], [...PEOPLE_IDS.slice(0, 5)]];
  const offers = [];
  for (const r of [1, 7, 99, 2147483647, 4294967295]) for (const taken of takens) {
    const o = drawOffers(r, taken as never);
    offers.push({ rng: r, taken, offers: o.offers, rngOut: o.rng });
  }
  return {
    config: { HERO_HP, MAX_MANA, START_HAND, MAX_HAND, MAX_BOARD, DECK_SIZE, MAX_ROUNDS, HERO_POWER_COST, FATIGUE_DAMAGE, STEP_SECONDS },
    peoples: { ids: PEOPLE_IDS, identity: PEOPLE_IDENTITY },
    cards: Object.values(CARDS), cardTexts: Object.fromEntries(Object.values(CARDS).map((c) => [c.id, describeCard(c)])), decks: PEOPLE_DECKS, heroPowers: HERO_POWERS, rng, offers,
  };
}

function canonicalVectors(): unknown {
  const values: unknown[] = [
    null, true, false, 0, 1, -7, 0.5, 123456789, 4294967295, '', 'abc', 'a"b\\c', 'ligne\nsuivante\ttab', '\u0001\u001f', 'L’apostrophe typographique', 'éàü ☠ 🪙',
    [], {}, [1, 'x', null, [2, [3]]], { b: 1, a: [2, 'x'] }, { z: {}, a: {}, é: 1, B: 2, '10': 3, '9': 4 }, { cle: 'valeur', n: { y: 2, x: 1 } },
    { target: { kind: 'hero', player: 'p1' }, type: 'playCard', player: 'p0', handIndex: 2 },
  ];
  return values.map((v) => ({ value: v, canonical: canonical(v), fnv: fnv1a(canonical(v)) }));
}

const FIXED_ACTIONS = (s: GameState): Action[] => {
  const cur = s.players[s.current], other = s.players.find((p) => p.id !== cur.id)!;
  const mine = cur.board[0];
  return [
    { type: 'playCard', player: cur.id, handIndex: 99 },
    { type: 'playCard', player: cur.id, handIndex: -1 },
    { type: 'playCard', player: cur.id, handIndex: 0.5 },
    { type: 'playCard', player: other.id, handIndex: 0 },
    { type: 'playCard', player: 'inconnu', handIndex: 0 },
    { type: 'attack', player: cur.id, attacker: 99999, target: { kind: 'hero', player: other.id } },
    { type: 'attack', player: cur.id, attacker: mine ? mine.uid : 1, target: { kind: 'minion', uid: 99999 } },
    { type: 'attack', player: cur.id, attacker: mine ? mine.uid : 1, target: { kind: 'hero', player: cur.id } },
    { type: 'heroPower', player: cur.id, target: { kind: 'minion', uid: 99999 } },
    { type: 'heroPower', player: other.id },
    { type: 'nextStep', player: other.id },
    { type: 'timeout', player: other.id },
    { type: 'choosePeople', player: cur.id, peopleId: 'orques' },
  ];
};

const TYPES = ['playCard', 'heroPower', 'attack', 'nextStep', 'timeout', 'choosePeople'] as const;

function mutations(s: GameState, a: Action, seed: number): Action[] {
  const out: Action[] = [];
  let r = seed;
  const rnd = (n: number): number => { const [v, next] = nextRandom(r); r = next; return Math.floor(v * n); };
  for (let i = 0; i < 4; i++) {
    const m: Record<string, unknown> = { ...a };
    switch (rnd(6)) {
      case 0: m.handIndex = rnd(9) - 1; break;
      case 1: m.player = s.players[rnd(s.players.length)].id; break;
      case 2: m.attacker = rnd(6); if (!('type' in m) || m.type !== 'attack') m.type = 'attack'; m.target = m.target ?? { kind: 'minion', uid: rnd(8) }; break;
      case 3: m.type = TYPES[rnd(TYPES.length)]; break;
      case 4: delete m.target; break;
      default: m.target = rnd(2) ? { kind: 'minion', uid: rnd(12) } : { kind: 'hero', player: s.players[rnd(s.players.length)].id }; break;
    }
    out.push(m as Action);
  }
  return out;
}

type Step = Record<string, unknown>;

function refusalsAt(s: GameState, action: Action, seed: number): unknown[] {
  const out: unknown[] = [];
  for (const a of [...FIXED_ACTIONS(s), ...mutations(s, action, seed)]) {
    try {
      const r = applyAction(s, a);
      out.push(r.ok ? { action: a, ok: true, hashAfter: hashOf(r.state) } : { action: a, ok: false, error: r.error });
    } catch { /* action mal formée : le moteur lève une exception, non comparée */ }
  }
  return out;
}

/** Cas limites rencontrés pendant la partie (pour vérifier que le corpus les couvre). */
function coverageOf(s: GameState, boardFull: boolean): Record<string, boolean> {
  const has = (t: string): boolean => s.log.some((l) => l.includes(t));
  return { fatigue: has('n\'a plus de cartes'), handFull: has('main pleine'), boardFull, roundLimit: has('Limite de'), eliminated: has('est éliminé') };
}

function playGame(n: number, seed: number, draft: boolean, full: boolean, policy: 'ai' | 'passive' = 'ai'): unknown {
  const options = { seed, draft, players: Array.from({ length: n }, (_, i) => ({ id: `p${i}`, name: `P${i}`, isAI: true })) };
  let s = newGame(options);
  const initialState = structuredClone(s);
  const steps: Step[] = [];
  let guard = 0;
  let boardFull = false;
  while (!s.finished) {
    if (++guard > 20000) throw new Error(`partie sans fin (n=${n}, seed=${seed})`);
    const player = s.players[s.current].id;
    const view = viewFor(s, player);
    const aiAction = chooseAction(view);
    const me = view.players.find((p) => p.id === player)!;
    const targets: Record<string, unknown> = {};
    for (const m of me.board) targets[String(m.uid)] = attackTargets(view, m.uid);
    // analyse d'interface pour le joueur courant (phases de jeu et de combat seulement : l'interface web ne l'utilise pas au draft)
    const analysis = view.phase === 'draft' ? null : { cards: (me.hand ?? []).map((_, i) => analyzeCard(view, i)), power: analyzeHeroPower(view), ready: readyAttackers(view) };
    const action: Action = policy === 'passive' ? { type: 'nextStep', player } : aiAction;
    const step: Step = { player, action, aiAction, hashBefore: hashOf(s), viewHash: hashOf(view), analysisHash: hashOf(analysis), targets, checkError: checkAction(view, action) };
    if (steps.length % 7 === 0) step.refusals = refusalsAt(s, action, seed * 1000 + steps.length);
    const before = s;
    const r = applyAction(s, action);
    if (!r.ok) throw new Error(`action refusée : ${r.error} (n=${n}, seed=${seed})`);
    s = r.state;
    if (s.players.some((p) => p.board.length >= MAX_BOARD)) boardFull = true;
    step.hashAfter = hashOf(s);
    if (full) {
      step.stateAfter = structuredClone(s);
      const d = diffViews(viewFor(before, 'p0'), viewFor(s, 'p0'));
      step.diff = d;
      step.shake = shakeIntensity(d.changes);
    }
    steps.push(step);
  }
  return { options, full, ...(full ? { initialState } : {}), initialHash: hashOf(initialState), steps, final: { winner: s.winner, round: s.round, finished: s.finished }, coverage: coverageOf(s, boardFull) };
}

/** Actions mal formées (types inattendus, champs manquants) sur des états fabriqués : le port doit les traiter comme le TS. */
function malformedCases(): unknown[] {
  const base = (people: 'sylvains' | 'nains' | 'orques', phase: 'play' | 'combat'): GameState => {
    const s = newGame({ seed: 5, players: [{ id: 'p0', name: 'P0', isAI: false }, { id: 'p1', name: 'P1', isAI: false }] });
    const me = s.players[0], foe = s.players[1];
    me.peopleId = people; me.hand = ['eclair', 'bandage', 'soldat', 'renfort']; me.mana = 8; me.maxMana = 8;
    me.board = [{ uid: 90, cardId: 'soldat', attack: 3, health: 3, maxHealth: 3, keywords: [], exhausted: false, attacked: false, bonusAttack: 0 }];
    foe.board = [{ uid: 91, cardId: 'recrue', attack: 1, health: 2, maxHealth: 2, keywords: [], exhausted: false, attacked: false, bonusAttack: 0 }];
    s.phase = phase;
    return s;
  };
  const play = base('sylvains', 'play'), power = base('nains', 'play'), fight = base('orques', 'combat');
  const draft = newGame({ seed: 5, draft: true, players: [{ id: 'p0', name: 'P0', isAI: false }, { id: 'p1', name: 'P1', isAI: false }] });
  const cases: Array<[GameState, unknown]> = [
    [play, { type: 'playCard', player: 'p0', handIndex: 0, target: { player: 'p1' } }],
    [play, { type: 'playCard', player: 'p0', handIndex: 0, target: { kind: 'minion' } }],
    [play, { type: 'playCard', player: 'p0', handIndex: 0, target: { kind: 'hero' } }],
    [play, { type: 'playCard', player: 'p0', handIndex: 0, target: 'x' }],
    [play, { type: 'playCard', player: 'p0', handIndex: 0, target: { kind: 'minion', uid: 'x' } }],
    [play, { type: 'playCard', player: 'p0', handIndex: 1, target: { kind: 'hero', player: 5 } }],
    [play, { type: 'playCard', player: 'p0', handIndex: 3, target: { player: 'p0' } }],
    [play, { type: 'playCard', player: 'p0', handIndex: '0' }],
    [play, { type: 'playCard', player: 'p0', handIndex: null }],
    [play, { type: 'playCard', player: 5, handIndex: 0 }],
    [play, { type: 7, player: 'p0' }],
    [play, { player: 'p0' }],
    [power, { type: 'heroPower', player: 'p0', target: { player: 'p1' } }],
    [power, { type: 'heroPower', player: 'p0', target: 'x' }],
    [power, { type: 'heroPower', player: 'p0' }],
    [fight, { type: 'heroPower', player: 'p0', target: { kind: 'minion', uid: 'x' } }],
    [fight, { type: 'attack', player: 'p0', attacker: 'a', target: { kind: 'hero', player: 'p1' } }],
    [fight, { type: 'attack', player: 'p0', attacker: 90, target: { kind: 'minion', uid: 'z' } }],
    [fight, { type: 'attack', player: 'p0', attacker: 90, target: { kind: 'hero', player: 7 } }],
    [fight, { type: 'attack', player: 'p0', attacker: 90, target: { player: 'p1' } }],
    [fight, { type: 'attack', player: 'p0', attacker: 90, target: 'x' }],
    [fight, { type: 'attack', player: 'p0', attacker: 90 }],
    [draft, { type: 'choosePeople', player: 'p0', peopleId: 5 }],
    [draft, { type: 'choosePeople', player: 'p0' }],
    [draft, { type: 'choosePeople', player: 7, peopleId: 'orques' }],
  ];
  const out: unknown[] = [];
  for (const [state, action] of cases) {
    try {
      const r = applyAction(state, action as Action);
      out.push({ state, action, ...(r.ok ? { ok: true, hashAfter: hashOf(r.state) } : { ok: false, error: r.error }) });
    } catch { /* le TS lève : comportement non défini, non comparé (voir apps/godot/README.md) */ }
  }
  return out;
}

/** Calculs visuels purs : secteurs de la table, particules d'ambiance, forme de la secousse. */
function visualData(): unknown {
  const sectors: Record<string, unknown> = {};
  const particles: Record<string, unknown> = {};
  for (const n of [2, 3, 4]) {
    const secs = sectorsFor(n);
    sectors[String(n)] = secs;
    for (const sec of secs) for (const people of PEOPLE_IDS) particles[`${n}:${people}:${sec.pos}`] = particlesFor(people, sec, 1);
  }
  const shakes = [0, 1, 3, 8, 16].map((i) => ({ intensity: i, offsets: shakeOffsets(i) }));
  const intensities = [
    { changes: [], value: 0 },
    ...[[-1, false, 'minion'], [-5, false, 'hero'], [-2, true, 'minion'], [3, false, 'hero'], [-9, true, 'hero']].map(([delta, dead, kind]) => {
      const changes = [{ target: kind === 'hero' ? { kind: 'hero', player: 'p0' } : { kind: 'minion', uid: 1 }, delta, dead }];
      return { changes, value: shakeIntensity(changes as never) };
    }),
  ];
  return { sectors, particles, shakes, intensities };
}

export const GAME_COUNTS = [2, 3, 4];
export const GAME_SEEDS = [1, 2, 3, 4, 5, 6, 7, 8];

/** Tous les fichiers de référence (chemin relatif à apps/godot/test/golden → contenu). Pur et déterministe. */
export function generate(): Record<string, string> {
  const files: Record<string, string> = {
    'static.json': JSON.stringify(staticData()),
    'canonical-vectors.json': JSON.stringify(canonicalVectors()),
    'malformed.json': JSON.stringify(malformedCases()),
    'visual.json': JSON.stringify(visualData()),
  };
  for (const n of GAME_COUNTS) for (const seed of GAME_SEEDS) for (const draft of [false, true]) {
    const full = seed === 2 && draft;
    files[`games/${n}p-${seed}-${draft ? 'draft' : 'nodraft'}.json`] = JSON.stringify(playGame(n, seed, draft, full));
  }
  // Parties passives : tout le monde passe son tour jusqu'à la limite de manches (fatigue, fin par limite).
  for (const n of [2, 4]) files[`games/passive-${n}p.json`] = JSON.stringify(playGame(n, 3, false, false, 'passive'));
  return files;
}
