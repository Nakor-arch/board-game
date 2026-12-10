import { FATIGUE_DAMAGE, HERO_HP, MAX_BOARD, MAX_HAND } from './config';
import { CARDS } from './cards';
import type { Effect, GameState, Minion, PlayerState, Target } from './types';

export function findPlayer(state: GameState, id: string): PlayerState | undefined {
  return state.players.find((p) => p.id === id);
}

export function findMinion(state: GameState, uid: number): { owner: PlayerState; minion: Minion } | null {
  for (const owner of state.players) {
    const minion = owner.board.find((m) => m.uid === uid);
    if (minion) return { owner, minion };
  }
  return null;
}

export function damageHero(p: PlayerState, amount: number, ignoreArmor = false): void {
  let left = amount;
  if (!ignoreArmor) {
    const absorbed = Math.min(p.armor, left);
    p.armor -= absorbed;
    left -= absorbed;
  }
  p.hp -= left;
}

export function drawCard(state: GameState, p: PlayerState): void {
  if (p.deck.length === 0) {
    damageHero(p, FATIGUE_DAMAGE, true);
    state.log.push(`${p.name} n'a plus de cartes et perd ${FATIGUE_DAMAGE} point de vie.`);
    return;
  }
  const card = p.deck.shift()!;
  if (p.hand.length >= MAX_HAND) state.log.push(`${p.name} a la main pleine : une carte est détruite.`);
  else p.hand.push(card);
}

export function summonMinion(state: GameState, owner: PlayerState, cardId: string, exhausted?: boolean): Minion | null {
  if (owner.board.length >= MAX_BOARD) return null;
  const def = CARDS[cardId];
  const keywords = [...(def.keywords ?? [])];
  const m: Minion = {
    uid: state.nextUid++, cardId, attack: def.attack!, health: def.health!, maxHealth: def.health!,
    keywords, exhausted: exhausted ?? !keywords.includes('charge'), attacked: false, bonusAttack: 0,
  };
  owner.board.push(m);
  return m;
}

export function checkEnd(state: GameState): void {
  if (state.finished) return;
  const alive = state.players.filter((p) => p.alive);
  if (alive.length <= 1) {
    state.finished = true;
    state.winner = alive[0]?.id ?? null;
    state.log.push(alive[0] ? `${alive[0].name} remporte la partie.` : 'Partie terminée sans vainqueur.');
  }
}

/** Retire les serviteurs morts, élimine les héros à 0, puis teste la fin de partie. */
export function removeDead(state: GameState): void {
  for (const p of state.players) {
    p.board = p.board.filter((m) => m.health > 0);
    if (p.alive && p.hp <= 0) {
      p.alive = false;
      p.hand = [];
      p.deck = [];
      p.board = [];
      state.log.push(`${p.name} est éliminé.`);
    }
  }
  checkEnd(state);
}

export function needsTarget(effect: Effect): boolean {
  return (effect.kind === 'damage' && effect.target === 'enemyAny') || effect.kind === 'heal' || effect.kind === 'buff';
}

export function hasValidTarget(state: GameState, owner: PlayerState, effect: Effect): boolean {
  if (effect.kind === 'buff') return owner.board.length > 0;
  if (effect.kind === 'damage' && effect.target === 'enemyAny') return state.players.some((p) => p.alive && p !== owner);
  return true;
}

function validateTarget(state: GameState, owner: PlayerState, effect: Effect, target?: Target): string | null {
  if (!target) return 'Cette carte demande une cible.';
  if (effect.kind === 'buff') {
    if (target.kind !== 'minion' || !owner.board.some((m) => m.uid === target.uid)) return 'La cible doit être un de vos serviteurs.';
  } else if (effect.kind === 'heal') {
    if (target.kind === 'hero' ? target.player !== owner.id : !owner.board.some((m) => m.uid === target.uid)) return 'La cible doit être votre héros ou un de vos serviteurs.';
  } else if (effect.kind === 'damage') {
    if (target.kind === 'hero') {
      const p = findPlayer(state, target.player);
      if (!p || !p.alive || p === owner) return 'La cible doit être un adversaire encore en jeu.';
    } else {
      const f = findMinion(state, target.uid);
      if (!f || f.owner === owner || !f.owner.alive) return 'La cible doit être un serviteur adverse.';
    }
  }
  return null;
}

/** Applique un effet. Renvoie un message d'erreur de cible, sinon null. N'appelle pas removeDead. */
export function applyEffect(state: GameState, owner: PlayerState, effect: Effect, target?: Target): string | null {
  if (needsTarget(effect)) {
    const err = validateTarget(state, owner, effect, target);
    if (err) return err;
  }
  switch (effect.kind) {
    case 'damage':
      if (effect.target === 'allEnemyMinions') {
        for (const p of state.players) if (p !== owner && p.alive) for (const m of p.board) m.health -= effect.amount;
      } else if (target!.kind === 'hero') damageHero(findPlayer(state, target!.player)!, effect.amount);
      else findMinion(state, (target as { uid: number }).uid)!.minion.health -= effect.amount;
      break;
    case 'heal':
      if (target!.kind === 'hero') owner.hp = Math.min(HERO_HP, owner.hp + effect.amount);
      else { const m = findMinion(state, (target as { uid: number }).uid)!.minion; m.health = Math.min(m.maxHealth, m.health + effect.amount); }
      break;
    case 'buff': {
      const m = findMinion(state, (target as { uid: number }).uid)!.minion;
      m.attack += effect.attack; m.health += effect.health; m.maxHealth += effect.health;
      break;
    }
    case 'draw':
      for (let i = 0; i < effect.amount; i++) drawCard(state, owner);
      break;
    case 'armor':
      owner.armor += effect.amount;
      break;
    case 'summon':
      for (let i = 0; i < effect.count; i++) summonMinion(state, owner, effect.cardId);
      break;
  }
  return null;
}
