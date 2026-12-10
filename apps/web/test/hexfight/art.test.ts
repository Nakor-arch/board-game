import { describe, it, expect } from 'vitest';
import { CARD_BACK_URL, artEl, cardArtUrl, peopleArtUrl } from '../../src/games/hexfight/art';

describe('art', () => {
  it('URLs conventionnelles', () => {
    expect(cardArtUrl('recrue')).toBe('/art/cards/recrue.webp');
    expect(peopleArtUrl('orques')).toBe('/art/peoples/orques.webp');
    expect(CARD_BACK_URL).toBe('/art/card-back.webp');
  });
  it('substitut présent, image retirée en cas d’erreur', () => {
    const el = artEl('/art/cards/x.webp', { color: '#123456', glyph: '⚔' });
    expect(el.querySelector('.hf-glyph')!.textContent).toBe('⚔');
    const img = el.querySelector('img')!;
    expect(img.getAttribute('src')).toBe('/art/cards/x.webp');
    img.dispatchEvent(new Event('error'));
    expect(el.querySelector('img')).toBeNull();
    expect(el.classList.contains('fallback')).toBe(true);
    expect(el.querySelector('.hf-glyph')).not.toBeNull();
  });
});
