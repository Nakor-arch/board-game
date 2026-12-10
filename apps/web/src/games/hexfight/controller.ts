import { applyAction, chooseAction, newGame, viewFor } from '@boardgame/hexfight';
import type { Action, GameState, GameView, PlayerId } from '@boardgame/hexfight';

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

  constructor(public state: GameState, public readonly humanId: PlayerId) {}

  get view(): GameView { return viewFor(this.state, this.humanId); }
  subscribe(fn: () => void): void { this.listeners.push(fn); }
  private emit(): void { for (const l of this.listeners) l(); }

  /** Joue les IA qui doivent l'être au départ, puis notifie. */
  start(): void {
    this.runAI();
    this.emit();
  }

  /** Renvoie le message d'erreur, ou null si l'action est acceptée. */
  dispatch(action: Action): string | null {
    const r = applyAction(this.state, action);
    if (!r.ok) return r.error;
    this.state = r.state;
    this.runAI();
    this.emit();
    return null;
  }

  /** Une action d'IA refusée est remplacée par une échéance de chrono pour ne jamais bloquer la partie. */
  private runAI(): void {
    let budget = 5000;
    while (!this.state.finished && this.currentIsAI() && budget-- > 0) {
      const id = this.currentId();
      const r = applyAction(this.state, chooseAction(viewFor(this.state, id)));
      if (r.ok) { this.state = r.state; continue; }
      const t = applyAction(this.state, { type: 'timeout', player: id });
      if (!t.ok) break;
      this.state = t.state;
    }
  }

  private currentId(): PlayerId { return this.state.players[this.state.current].id; }
  private currentIsAI(): boolean { return this.state.players[this.state.current].isAI; }
}
