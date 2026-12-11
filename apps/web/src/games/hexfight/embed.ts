import { h } from '../../dom';

/** Adresse de l'export Web de Godot (apps/web/public/hexfight/, produit par `npm run godot:web`). */
export function hexfightUrl(base: string): string {
  return `${base.endsWith('/') ? base : base + '/'}hexfight/index.html`;
}

/**
 * Vrai si l'export est servi. Le serveur de dev répond 200 avec la page du site pour une adresse inconnue (repli SPA) :
 * on lit donc la page et on cherche la configuration que Godot y écrit.
 */
export async function probeExport(url: string, fetchFn: typeof fetch = fetch): Promise<boolean> {
  try {
    const r = await fetchFn(url);
    if (!r.ok) return false;
    return (await r.text()).includes('GODOT_CONFIG');
  } catch {
    return false;
  }
}

export const MISSING_MESSAGE = 'La version Godot de HexFight n\'est pas exportée. Lancez `npm run godot:web` puis rechargez la page.';

/**
 * Monte le jeu Godot dans une iframe, après avoir vérifié que l'export existe.
 * Renvoie la fonction de nettoyage (annule la vérification en cours, retire l'iframe : Godot s'arrête).
 */
export function mountEmbed(root: HTMLElement, opts: { base?: string; fetchFn?: typeof fetch } = {}): () => void {
  let disposed = false;
  const url = hexfightUrl(opts.base ?? '/');
  root.replaceChildren();
  void probeExport(url, opts.fetchFn).then((ok) => {
    if (disposed) return;
    if (!ok) {
      root.replaceChildren(h('p', { class: 'hf-embed-missing', role: 'alert' }, MISSING_MESSAGE));
      return;
    }
    root.replaceChildren(h('iframe', { class: 'hf-embed', src: url, title: 'HexFight', allow: 'fullscreen', loading: 'eager' }));
  });
  return () => {
    disposed = true;
    root.replaceChildren();
  };
}
