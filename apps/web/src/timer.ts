export function createTurnTimer(
  seconds: number,
  onTick: (left: number) => void,
  onExpire: () => void,
  clock: { now(): number } = Date,
): { start(): void; stop(): void } {
  let handle: ReturnType<typeof setInterval> | null = null;
  const stop = () => { if (handle !== null) { clearInterval(handle); handle = null; } };
  return {
    start() {
      stop();
      const end = clock.now() + seconds * 1000;
      onTick(seconds);
      handle = setInterval(() => {
        const left = Math.max(0, Math.ceil((end - clock.now()) / 1000));
        onTick(left);
        if (left <= 0) { stop(); onExpire(); }
      }, 250);
    },
    stop,
  };
}
