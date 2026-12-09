import { answerTrade, applyAction, chooseAction, viewFor } from '@boardgame/engine';
import type { Action, GameState, GameView, PlayerId } from '@boardgame/engine';

export class GameController {
  private listeners: Array<() => void> = [];
  notices: string[] = [];

  constructor(public state: GameState, public readonly humanId: PlayerId) {}

  get view(): GameView { return viewFor(this.state, this.humanId); }
  subscribe(fn: () => void): void { this.listeners.push(fn); }
  private emit(): void { for (const l of this.listeners) l(); }

  /** Renvoie le message d'erreur, ou null si l'action est acceptée. */
  dispatch(action: Action): string | null {
    const r = applyAction(this.state, action);
    if (!r.ok) return r.error;
    this.state = r.state;
    if (action.type === 'proposeTrade') this.letAIAnswer(action.to);
    if ((action.type === 'endTurn' || action.type === 'timeout') && !this.state.finished) this.runAITurns();
    this.emit();
    return null;
  }

  private letAIAnswer(to: PlayerId): void {
    const target = this.state.players.find((p) => p.id === to);
    if (!target?.isAI) return;
    const answer = answerTrade(viewFor(this.state, to));
    const r = applyAction(this.state, answer);
    if (r.ok) {
      this.state = r.state;
      this.notices.push(answer.type === 'respondTrade' && answer.accept ? `${target.name} accepte l'échange` : `${target.name} refuse l'échange`);
    } else {
      this.state = { ...this.state, pendingTrade: null };
      this.notices.push(`${target.name} ne peut pas répondre : offre annulée`);
    }
  }

  private runAITurns(): void {
    while (!this.state.finished && this.state.players[this.state.current].isAI) {
      const id = this.state.players[this.state.current].id;
      for (let guard = 0; guard < 300; guard++) {
        const a = chooseAction(viewFor(this.state, id));
        const r = applyAction(this.state, a);
        if (!r.ok) { this.state = applyOrSkip(this.state, id); break; }
        this.state = r.state;
        if (a.type === 'endTurn' || this.state.finished) break;
      }
    }
  }
}

/** Filet de sécurité : si une action d'IA est refusée, on termine simplement son tour. */
function applyOrSkip(state: GameState, id: PlayerId): GameState {
  const r = applyAction(state, { type: 'endTurn', player: id });
  return r.ok ? r.state : state;
}
