import { STEP_SECONDS, viewFor } from '@boardgame/hexfight';
import type { GameView } from '@boardgame/hexfight';
import { createTurnTimer } from '../../timer';
import { HexFightController, createGame } from './controller';
import type { SetupConfig } from './controller';
import { renderGame } from './hud';
import type { Mode, UI } from './hud';
import { isMyTurn } from '@boardgame/hexfight';
import { Playback } from './playback';
import type { FX } from './playback';
import { showSetup } from './setup';

const stepKeyOf = (v: GameView): string => `${v.round}:${v.current}:${v.phase}:${v.finished}`;

export function mount(root: HTMLElement): () => void {
  let disposed = false;
  let stop: () => void = () => {};

  function startGame(cfg: SetupConfig): void {
    if (disposed) return;
    const controller = new HexFightController(createGame(cfg), 'human');
    let mode: Mode = { kind: 'idle' };
    let error = '';
    let left: number = STEP_SECONDS.play;
    let stepKey = '';
    let timer: { start(): void; stop(): void } = { start() {}, stop() {} };

    const playback: Playback = new Playback({
      root, human: 'human', initial: controller.view,
      render: (view, fx) => draw(view, fx),
      onDone: () => syncTimer(playback.view),
    });
    stop = () => { timer.stop(); playback.cancel(); };

    const expire = (): void => {
      if (disposed || playback.locked) return;
      mode = { kind: 'idle' };
      error = controller.dispatch({ type: 'timeout', player: 'human' }) ?? '';
      if (error) draw(playback.view, {});
    };

    const ui: UI = {
      get mode() { return mode; }, set mode(v) { mode = v; },
      get error() { return error; }, set error(v) { error = v; },
      get secondsLeft() { return left; }, set secondsLeft(v) { left = v; },
      get locked() { return playback.locked; },
      onAction: (a) => {
        if (disposed || playback.locked) return;
        const prev = mode;
        mode = { kind: 'idle' };
        error = '';
        const err = controller.dispatch(a);
        if (err) { mode = prev; error = err; draw(playback.view, {}); }
      },
      onMode: (m) => { if (playback.locked) return; mode = m; error = ''; draw(playback.view, {}); },
      onBlocked: (reason) => { if (playback.locked) return; error = reason; draw(playback.view, {}); },
      onReplay: () => { stop(); showSetup(root, startGame); },
    };

    function draw(view: GameView, fx: FX): void {
      if (disposed) return;
      renderGame(root, view, ui, fx);
    }

    // Le chrono repart à chaque nouvelle étape de mon tour, avec la durée de cette étape.
    function syncTimer(view: GameView): void {
      if (disposed || playback.locked) return;
      const key = stepKeyOf(view);
      if (key === stepKey) return;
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

    // Chaque action (la mienne comme celles des IA) est rejouée une par une, avec ses animations.
    controller.subscribe(() => {
      const frames = controller.takeFrames();
      if (frames.length === 0) { playback.setShown(controller.view); draw(controller.view, {}); syncTimer(controller.view); return; }
      // Si la lecture quitte mon étape, l'ancien chrono ne doit pas continuer pendant que les IA jouent.
      if (frames.some((f) => stepKeyOf(viewFor(f.state, 'human')) !== stepKey)) { timer.stop(); stepKey = ''; }
      playback.play(frames);
    });
    controller.start();
    draw(playback.view, {});
    syncTimer(playback.view);
  }

  showSetup(root, startGame);
  return () => {
    disposed = true;
    stop();
    root.replaceChildren();
  };
}
