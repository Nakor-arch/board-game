import type { Difficulty } from '@boardgame/engine';

export type SetupConfig = { name: string; aiCount: 1 | 2 | 3; difficulty: Difficulty; seed: number };

export const DIFFICULTY_LABELS: Record<Difficulty, string> = {
  easy: 'Facile (45 s)', normal: 'Normal (30 s)', fast: 'Rapide (20 s)', hardcore: 'Hardcore (10 s)',
};

export function showSetup(root: HTMLElement, onStart: (cfg: SetupConfig) => void): void {
  root.replaceChildren();
  const form = document.createElement('form');
  form.className = 'setup';
  form.innerHTML = `
    <h1>Board Game</h1>
    <label>Votre nom <input id="setup-name" value="Joueur" maxlength="20"></label>
    <label>Nombre d'IA adverses
      <select id="setup-ai"><option value="1">1</option><option value="2">2</option><option value="3">3</option></select>
    </label>
    <label>Niveau de difficulté
      <select id="setup-difficulty">${(Object.keys(DIFFICULTY_LABELS) as Difficulty[])
        .map((d) => `<option value="${d}"${d === 'normal' ? ' selected' : ''}>${DIFFICULTY_LABELS[d]}</option>`).join('')}</select>
    </label>
    <button class="primary" type="submit">Lancer la partie</button>`;
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    const val = (id: string) => (form.querySelector('#' + id) as HTMLInputElement | HTMLSelectElement).value;
    onStart({
      name: val('setup-name').trim() || 'Joueur',
      aiCount: Number(val('setup-ai')) as 1 | 2 | 3,
      difficulty: val('setup-difficulty') as Difficulty,
      seed: Math.floor(Math.random() * 2 ** 31),
    });
  });
  root.appendChild(form);
}
