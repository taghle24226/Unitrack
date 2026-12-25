import { Action, assembler } from '../noyau';
import { controlerPartages } from '../fichiers/billets';
import * as agenda from './agenda';
import * as consoleReseau from './console';
import * as cv from './cv';
import * as fils from './fils';
import * as offres from './offres';
import * as profil from './profil';
import * as propositions from './propositions';

export { membreModifie, quotidien, toucheReseau } from './diffusion';

controlerPartages(cv.verifierPartage);

/** UniTrack Connect : opportunités des enseignants, recrutement des établissements. */
export const actions: Record<string, Action> = assembler({ agenda, profil, offres, fils, propositions, cv, console: consoleReseau });
