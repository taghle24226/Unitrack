// Dernier code de second facteur « envoyé » par l'émulateur Auth local.
import { HOTE } from './outils.mjs';

const r = await fetch(`http://${HOTE}:9099/emulator/v1/projects/unitrack-2026/verificationCodes`, { headers: { Authorization: 'Bearer owner' } });
const dernier = (await r.json()).verificationCodes?.at(-1);
console.log(dernier ? `Code : ${dernier.code}` : 'Aucun code demandé. Connectez-vous d\'abord dans l\'application.');
