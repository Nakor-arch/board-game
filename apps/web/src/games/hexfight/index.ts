import { STEP_SECONDS } from '@boardgame/hexfight';
import { createTurnTimer } from '../../timer';
import { HexFightController, createGame } from './controller';
import type { SetupConfig } from './controller';
import { renderGame } from './hud';
import type { Mode, UI } from './hud';
import { isMyTurn } from './interaction';
import { showSetup } from './setup';

export function mount(root: HTMLElement): () => void {
  let disposed = false;
  let stopTimer: () => void = () => {};

  function startGame(cfg: SetupConfig): void {
    if (disposed) return;
    const controller = new HexFightController(createGame(cfg), 'human');
    let mode: Mode = { kind: 'idle' };
    let error = '';
    let left: number = STEP_SECONDS.play;
    let stepKey = '';
    let timer: { start(): void; stop(): void } = { start() {}, stop() {} };
    stopTimer = () => timer.stop();

    const expire = (): void => {
      if (disposed) return;
      mode = { kind: 'idle' };
      error = controller.dispatch({ type: 'timeout', player: 'human' }) ?? '';
      if (error) render();
    };

    const ui: UI = {
      get mode() { return mode; }, set mode(v) { mode = v; },
      get error() { return error; }, set error(v) { error = v; },
      get secondsLeft() { return left; }, set secondsLeft(v) { left = v; },
      onAction: (a) => {
        if (disposed) return;
        const prev = mode;
        mode = { kind: 'idle' };
        error = '';
        const err = controller.dispatch(a);
        if (err) { mode = prev; error = err; render(); }
      },
      onMode: (m) => { mode = m; error = ''; render(); },
      onBlocked: (reason) => { error = reason; render(); },
      onReplay: () => { timer.stop(); showSetup(root, startGame); },
    };

    function render(): void {
      if (disposed) return;
      const view = controller.view;
      // Le chrono repart à chaque nouvelle étape de mon tour, avec la durée de cette étape.
      const key = `${view.round}:${view.current}:${view.phase}:${view.finished}`;
      if (key !== stepKey) {
        stepKey = key;
        timer.stop();
        if (isMyTurn(view) && (view.phase === 'play' || view.phase === 'combat')) {
          timer = createTurnTimer(STEP_SECONDS[view.phase], (n) => {
            left = n;
            const el = document.getElementById('timer');
            if (el) { el.textContent = `${n} s`; el.classList.toggle('low', n <= 3); }
          }, expire);
          timer.start();
        }
      }
      renderGame(root, view, ui);
    }

    controller.subscribe(render);
    controller.start();
  }

  showSetup(root, startGame);
  return () => {
    disposed = true;
    stopTimer();
    root.replaceChildren();
  };
}
