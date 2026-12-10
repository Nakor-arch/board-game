import { HERO_HP } from './config';
import { CARDS } from './cards';
import { HERO_POWERS } from './heroPowers';
import { attackTargets, checkAction } from './options';
import type { GameView, PlayerView } from './view';
import type { Action, Effect, Minion, Target } from './types';

const strength = (m: Minion) => m.attack + m.health;

function enemyHeroTarget(view: GameView): Target | undefined {
  const foes = view.players.filter((p) => p.id !== view.me && p.alive).sort((a, b) => a.hp - b.hp);
  return foes[0] ? { kind: 'hero', player: foes[0].id } : undefined;
}

function targetFor(view: GameView, me: PlayerView, effect: Effect | undefined): Target | undefined {
  if (!effect) return undefined;
  if (effect.kind === 'damage' && effect.target === 'enemyAny') return enemyHeroTarget(view);
  if (effect.kind === 'buff') {
    const best = [...me.board].sort((a, b) => strength(b) - strength(a))[0];
    return best ? { kind: 'minion', uid: best.uid } : undefined;
  }
  if (effect.kind === 'heal') return { kind: 'hero', player: me.id };
  return undefined;
}

function playAction(view: GameView, me: PlayerView): Action | null {
  const hand = me.hand ?? [];
  const order = hand.map((id, i) => ({ id, i })).sort((a, b) => (CARDS[b.id]?.cost ?? 0) - (CARDS[a.id]?.cost ?? 0));
  for (const { id, i } of order) {
    const card = CARDS[id];
    if (!card || card.cost > me.mana) continue;
    const effect = card.type === 'spell' ? card.effect : card.battlecry;
    if (effect?.kind === 'heal' && me.hp > HERO_HP - 3) continue;
    const action: Action = { type: 'playCard', player: me.id, handIndex: i, target: targetFor(view, me, effect) };
    if (checkAction(view, action) === null) return action;
  }
  return null;
}

function heroPowerAction(view: GameView, me: PlayerView): Action | null {
  if (me.heroPowerUsed) return null;
  const needs = HERO_POWERS[me.peopleId].needs;
  let action: Action | null = null;
  if (needs === 'none') action = { type: 'heroPower', player: me.id };
  else if (needs === 'friendlyMinion') {
    const pool = me.peopleId === 'nomades' ? me.board.filter((m) => m.exhausted) : me.board;
    const best = [...pool].sort((a, b) => strength(b) - strength(a))[0];
    if (best) action = { type: 'heroPower', player: me.id, target: { kind: 'minion', uid: best.uid } };
  } else if (needs === 'friendlyAny') {
    if (me.hp <= HERO_HP - 2) action = { type: 'heroPower', player: me.id, target: { kind: 'hero', player: me.id } };
  } else if (needs === 'handCard') {
    const hand = me.hand ?? [];
    if (hand.length > 1) {
      let idx = 0;
      hand.forEach((id, i) => { if ((CARDS[id]?.cost ?? 0) < (CARDS[hand[idx]]?.cost ?? 0)) idx = i; });
      action = { type: 'heroPower', player: me.id, handIndex: idx };
    }
  }
  return action && checkAction(view, action) === null ? action : null;
}

function combatAction(view: GameView, me: PlayerView): Action | null {
  for (const m of me.board) {
    const power = m.attack + m.bonusAttack;
    if (m.exhausted || m.attacked || power <= 0) continue;
    const targets = attackTargets(view, m.uid);
    const minionOf = (t: Target) => (t.kind === 'minion' ? view.players.flatMap((p) => p.board).find((x) => x.uid === t.uid) : undefined);
    const heroHp = (t: Target) => (t.kind === 'hero' ? view.players.find((p) => p.id === t.player)!.hp : Infinity);
    const isHero = (t: Target) => t.kind === 'hero';
    const kills = targets.filter((t) => { const x = minionOf(t); return x && x.health <= power && x.attack + x.bonusAttack < m.health; })
      .sort((a, b) => strength(minionOf(b)!) - strength(minionOf(a)!));
    const heroes: Target[] = targets.filter(isHero).sort((a, b) => heroHp(a) - heroHp(b));
    const rest = targets.filter((t) => !kills.includes(t) && !heroes.includes(t));
    for (const target of [...kills, ...heroes, ...rest]) {
      const action: Action = { type: 'attack', player: me.id, attacker: m.uid, target };
      if (checkAction(view, action) === null) return action;
    }
  }
  return null;
}

/** Une action à la fois pour `view.me`. Toute action renvoyée est légale. */
export function chooseAction(view: GameView): Action {
  const me = view.players.find((p) => p.id === view.me)!;
  if (view.phase === 'draft') {
    const offer = view.draft?.offers[0];
    if (offer) return { type: 'choosePeople', player: me.id, peopleId: offer };
    return { type: 'timeout', player: me.id };
  }
  const found = view.phase === 'play' ? (playAction(view, me) ?? heroPowerAction(view, me)) : combatAction(view, me);
  return found ?? { type: 'nextStep', player: me.id };
}
