import { Ctx, empreinte, jeton, pf, plusJours, ts } from '../noyau';

/** Lien de cinq minutes. [partageId] : droit relu au téléchargement. */
export async function billet(ctx: Ctx, chemin: string, partageId = '') {
  const secret = jeton();
  await pf('billets').doc(empreinte(secret)).create({ chemin, uid: ctx.uid, partageId, expireLe: ts(plusJours(ctx.maintenant, 5 / 1440)) });
  return { billet: secret };
}

/** Contrôles propres à un module, relus quand le fichier est servi. */
type Controle = (uid: string, partageId: string, maintenant: Date) => Promise<boolean>;
let controle: Controle | null = null;
export const controlerPartages = (c: Controle) => { controle = c; };
export const partageValable = async (uid: string, partageId: string) => !!controle && controle(uid, partageId, new Date());
