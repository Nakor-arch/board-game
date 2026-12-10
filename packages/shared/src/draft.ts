import { PEOPLE_IDS } from './peoples';
import type { PeopleId } from './peoples';
import { nextRandom } from './rng';

/** Tire 3 peuples au hasard parmi ceux qui ne sont pas encore pris. */
export function drawOffers(rng: number, taken: PeopleId[]): { offers: PeopleId[]; rng: number } {
  const pool = PEOPLE_IDS.filter((p) => !taken.includes(p));
  const offers: PeopleId[] = [];
  let seed = rng;
  while (offers.length < 3 && pool.length > 0) {
    const [v, next] = nextRandom(seed);
    seed = next;
    offers.push(pool.splice(Math.floor(v * pool.length), 1)[0]);
  }
  return { offers, rng: seed };
}
