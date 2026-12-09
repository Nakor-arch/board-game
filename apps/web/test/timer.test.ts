import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { createTurnTimer } from '../src/timer';

describe('timer', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it('décompte puis expire une seule fois', () => {
    const ticks: number[] = []; const onExpire = vi.fn();
    const t = createTurnTimer(3, (n) => ticks.push(n), onExpire);
    t.start();
    vi.advanceTimersByTime(1100);
    expect(ticks.at(-1)).toBe(2);
    vi.advanceTimersByTime(5000);
    expect(onExpire).toHaveBeenCalledTimes(1);
    expect(ticks.at(-1)).toBe(0);
    expect([...ticks].sort((a, b) => b - a)).toEqual(ticks);
  });
  it('stop empêche l’expiration', () => {
    const onExpire = vi.fn();
    const t = createTurnTimer(2, () => {}, onExpire);
    t.start(); vi.advanceTimersByTime(500); t.stop(); vi.advanceTimersByTime(5000);
    expect(onExpire).not.toHaveBeenCalled();
  });
});
