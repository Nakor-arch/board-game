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
    this.runAITurns();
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

  /** Joue les tours des IA tant que c'est à une IA ; une action refusée termine son tour par une échéance de chrono. */
  private runAITurns(): void {
    let budget = 5000;
    while (!this.state.finished && this.state.players[this.state.current].isAI && budget-- > 0) {
      const id = this.state.players[this.state.current].id;
      const a = chooseAction(viewFor(this.state, id));
      const r = applyAction(this.state, a);
      this.state = r.ok ? r.state : this.skip(id);
    }
  }

  private skip(id: PlayerId): GameState {
    const r = applyAction(this.state, { type: 'timeout', player: id });
    return r.ok ? r.state : this.state;
  }
}
