// Contrats et factures entre UniTrack et les établissements. Chaque fichier a une
// seule responsabilité ; ce point d'entrée réunit leurs actions.
import { Action, assembler } from '../noyau';
import * as offres from './offres';
import * as demandes from './demandes';
import * as devis from './devis';
import * as contrats from './contrats';
import * as paiements from './paiements';
import * as essais from './essais';

export { MODULES } from './offres';
export { echeances } from './echeances';
export { EvenementPaiement, traiterEvenement } from './evenements';

export const actions: Record<string, Action> = assembler({ offres, demandes, devis, contrats, paiements, essais });
