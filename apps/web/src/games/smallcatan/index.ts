import { STEP_SECONDS, computeScores, newGame, winnerOf } from '@boardgame/engine';
import type { Action, Hex } from '@boardgame/engine';
import { GameController } from './controller';
import { renderGame } from './hud';
import type { UI } from './hud';
import { showSetup } from './setup';
import type { SetupConfig } from './setup';
import { createTurnTimer } from '../../timer';

export function mount(root: HTMLElement): () => void {
  let disposed = false;
  let stopTimer: () => void = () => {};

  function startGame(cfg: SetupConfig): void {
    if (disposed) return;
    const players = [{ id: 'human', name: cfg.name, isAI: false }, ...Array.from({ length: cfg.aiCount }, (_, i) => ({ id: `ai${i}`, name: `IA ${i + 1}`, isAI: true }))];
    const controller = new GameController(newGame({ seed: cfg.seed, players, draft: true }), 'human');
    let selected: Hex | null = null;
    let error = '';
    let left: number = STEP_SECONDS;
    let stepKey = '';

    const timer = createTurnTimer(STEP_SECONDS, (n) => {
      left = n;
      const el = document.getElementById('timer');
      if (el) { el.textContent = `${n} s`; el.classList.toggle('low', n <= 3); }
    }, () => {
      if (disposed) return;
      selected = null;
      error = controller.dispatch({ type: 'timeout', player: 'human' }) ?? '';
      if (error) render();
    });

    stopTimer = () => timer.stop();

    const ui: UI = {
      get selected() { return selected; }, set selected(v) { selected = v; },
      get error() { return error; }, set error(v) { error = v; },
      notices: controller.notices,
      get secondsLeft() { return left; }, set secondsLeft(v) { left = v; },
      onSelect: (hex) => { selected = hex; error = ''; render(); },
      onAction: (a: Action) => {
        const keep = selected;
        error = '';
        if (a.type === 'endTurn' || a.type === 'decline' || a.type === 'nextStep') selected = null;
        const err = controller.dispatch(a);
        if (err) { error = err; selected = keep; render(); }
      },
      onReplay: () => { timer.stop(); showSetup(root, startGame); },
    };

    function render(): void {
      if (disposed) return;
      const view = controller.view;
      const myTurn = !view.finished && view.phase !== 'draft' && view.players[view.current].id === 'human';
      // Le chrono de 10 s repart à chaque nouvelle étape de notre tour.
      const key = `${view.round}:${view.current}:${view.phase}:${view.finished}`;
      if (key !== stepKey) {
        stepKey = key;
        timer.stop();
        if (myTurn) timer.start();
      }
      renderGame(root, view, ui, view.finished ? { scores: computeScores(controller.state), winner: winnerOf(controller.state) } : undefined);
    }
    controller.subscribe(render);
    render();
  }

  showSetup(root, startGame);
  return () => {
    disposed = true;
    stopTimer();
    root.replaceChildren();
  };
}

