import { GAMES } from './games/registry';
import { startRouter } from './router';

startRouter(document.getElementById('app')!, GAMES);
