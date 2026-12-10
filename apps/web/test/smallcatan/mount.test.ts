// @vitest-environment jsdom
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { mount } from '../../src/games/smallcatan';

const launch = (root: HTMLElement) => root.querySelector('form')!.dispatchEvent(new Event('submit', { cancelable: true }));

describe('smallcatan mount', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it('affiche le formulaire de configuration', () => {
    const root = document.createElement('div');
    const dispose = mount(root);
    expect(root.querySelector('form.setup')).not.toBeNull();
    dispose();
  });

  it('dispose arrête le chrono et vide root, sans rendu ultérieur', () => {
    const root = document.createElement('div');
    document.body.appendChild(root);
    const dispose = mount(root);
    launch(root);
    expect(root.querySelector('#timer')).not.toBeNull();
    dispose();
    expect(root.childElementCount).toBe(0);
    vi.advanceTimersByTime(60_000);
    expect(root.childElementCount).toBe(0);
    root.remove();
  });

  it('remonter après dispose ne laisse qu’un seul formulaire', () => {
    const root = document.createElement('div');
    mount(root)();
    const dispose = mount(root);
    expect(root.querySelectorAll('form.setup')).toHaveLength(1);
    dispose();
  });
});
