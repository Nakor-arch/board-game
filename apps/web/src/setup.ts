export type SetupConfig = { name: string; aiCount: 1 | 2 | 3; seed: number };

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
    <p class="muted">Chaque étape de votre tour dure 10 secondes : terraformation, recrutement, conquête.</p>
    <button class="primary" type="submit">Lancer la partie</button>`;
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    const val = (id: string) => (form.querySelector('#' + id) as HTMLInputElement | HTMLSelectElement).value;
    onStart({
      name: val('setup-name').trim() || 'Joueur',
      aiCount: Number(val('setup-ai')) as 1 | 2 | 3,
      seed: Math.floor(Math.random() * 2 ** 31),
    });
  });
  root.appendChild(form);
}
