import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { mount } from '../../src/games/hexfight';
import { drain } from './helpers';

const launch = (root: HTMLElement) => root.querySelector('form')!.dispatchEvent(new Event('submit', { cancelable: true }));

describe('hexfight mount', () => {
  beforeEach(() => vi.useFakeTimers());
  afterEach(() => vi.useRealTimers());

  it('configuration puis choix du peuple, sans chrono', () => {
    const root = document.createElement('div');
    const dispose = mount(root);
    expect(root.querySelector('form.setup')).not.toBeNull();
    launch(root);
    expect(root.querySelectorAll('button.hf-choice')).toHaveLength(3);
    expect(root.querySelector('#timer')).toBeNull();
    dispose();
  });
  it('dispose arrête le chrono, vide root, plus aucun rendu ensuite', () => {
    const root = document.createElement('div');
    document.body.appendChild(root);
    const dispose = mount(root);
    launch(root);
    (root.querySelector('button.hf-choice') as HTMLElement).click();
    drain(root);
    expect(root.querySelector('#timer')).not.toBeNull();
    dispose();
    expect(root.childElementCount).toBe(0);
    vi.advanceTimersByTime(60_000);
    expect(root.childElementCount).toBe(0);
    root.remove();
  });
  it('remonter après dispose ne laisse qu’un formulaire', () => {
    const root = document.createElement('div');
    mount(root)();
    const dispose = mount(root);
    expect(root.querySelectorAll('form.setup')).toHaveLength(1);
    dispose();
  });
});
