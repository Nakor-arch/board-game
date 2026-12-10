import { applyAction, chooseAction, newGame, viewFor } from '@boardgame/hexfight';
import type { Action, GameState, GameView, PlayerId } from '@boardgame/hexfight';

/** Une action appliquée et l'état juste après : l'interface les rejoue une par une. */
export type Frame = { action: Action; player: PlayerId; state: GameState; cardId?: string };

export type SetupConfig = { name: string; aiCount: 1 | 2 | 3; seed: number };

export function createGame(cfg: SetupConfig): GameState {
  const players = [
    { id: 'human', name: cfg.name, isAI: false },
    ...Array.from({ length: cfg.aiCount }, (_, i) => ({ id: `ai${i}`, name: `IA ${i + 1}`, isAI: true })),
  ];
  return newGame({ seed: cfg.seed, players, draft: true });
}

export class HexFightController {
  private listeners: Array<() => void> = [];
  private frames: Frame[] = [];

  constructor(public state: GameState, public readonly humanId: PlayerId) {}

  get view(): GameView { return viewFor(this.state, this.humanId); }
  subscribe(fn: () => void): void { this.listeners.push(fn); }
  private emit(): void { for (const l of this.listeners) l(); }

  /** Récupère (et vide) les actions appliquées depuis le dernier appel. */
  takeFrames(): Frame[] {
    const f = this.frames;
    this.frames = [];
    return f;
  }

  private record(action: Action, before: GameState): void {
    const owner = before.players.find((p) => p.id === action.player);
    const cardId = action.type === 'playCard' ? owner?.hand[action.handIndex] : undefined;
    this.frames.push({ action, player: action.player, state: this.state, cardId });
  }

  /** Joue les IA qui doivent l'être au départ, puis notifie. */
  start(): void {
    this.runAI();
    this.emit();
  }

  /** Renvoie le message d'erreur, ou null si l'action est acceptée. */
  dispatch(action: Action): string | null {
    const r = applyAction(this.state, action);
    if (!r.ok) return r.error;
    const before = this.state;
    this.state = r.state;
    this.record(action, before);
    this.runAI();
    this.emit();
    return null;
  }

  /** Une action d'IA refusée est remplacée par une échéance de chrono pour ne jamais bloquer la partie. */
  private runAI(): void {
    let budget = 5000;
    while (!this.state.finished && this.currentIsAI() && budget-- > 0) {
      const id = this.currentId();
      const before = this.state;
      const action = chooseAction(viewFor(this.state, id));
      const r = applyAction(this.state, action);
      if (r.ok) { this.state = r.state; this.record(action, before); continue; }
      const fallback: Action = { type: 'timeout', player: id };
      const t = applyAction(this.state, fallback);
      if (!t.ok) break;
      this.state = t.state;
      this.record(fallback, before);
    }
  }

  private currentId(): PlayerId { return this.state.players[this.state.current].id; }
  private currentIsAI(): boolean { return this.state.players[this.state.current].isAI; }
}
