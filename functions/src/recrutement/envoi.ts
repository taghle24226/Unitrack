import { getMessaging } from 'firebase-admin/messaging';
import { DocumentData } from 'firebase-admin/firestore';
import { EMULATEUR, db, empreinte, ts } from '../noyau';
import { traiterAvec } from '../noyau/file';
import { TypeAvis, config, rs } from './modele';

// Avis sur téléphone. Il dit seulement qu'il y a du nouveau : l'écran verrouillé
// ne montre ni nom, ni établissement, ni contenu.

const TEXTES: Record<string, Record<'fr' | 'ar' | 'en', string>> = {
  offre: { fr: 'Une nouvelle opportunité correspond à vos alertes.', en: 'A new opportunity matches your alerts.', ar: 'فرصة جديدة تطابق تنبيهاتك.' },
  disponibilite: { fr: 'Un enseignant propose des disponibilités.', en: 'A teacher is offering availability.', ar: 'أستاذ يعرض أوقات توفره.' },
  message: { fr: 'Vous avez un nouveau message.', en: 'You have a new message.', ar: 'لديك رسالة جديدة.' },
  resume: { fr: 'Votre résumé des opportunités est prêt.', en: 'Your opportunities digest is ready.', ar: 'ملخص الفرص جاهز.' },
  autre: { fr: 'Vous avez du nouveau dans vos échanges.', en: 'There is an update in your conversations.', ar: 'هناك جديد في محادثاتك.' },
};
const texteDe = (type: string, langue: string) => (TEXTES[type] ?? TEXTES.autre)[langue === 'ar' || langue === 'en' ? langue : 'fr'];

interface Colis { uids: string[]; type: TypeAvis; cle: string; lien: DocumentData }
/** Un colis porte au plus 200 personnes, un téléphone par compte et par jeton. */
traiterAvec('reseau.push', async (d) => {
  const { uids, type, cle, lien } = d as Colis;
  const c = await config();
  if (!EMULATEUR && !c.push) return;
  const appareils: FirebaseFirestore.QueryDocumentSnapshot[] = [];
  for (let i = 0; i < uids.length; i += 30) appareils.push(...(await rs('appareils').where('uid', 'in', uids.slice(i, i + 30)).get()).docs);
  if (!appareils.length) return;
  const messages = appareils.map((x) => ({
    token: x.get('jeton') as string, notification: { title: 'UniTrack', body: texteDe(type, x.get('langue')) }, data: { ecran: String(lien.ecran), id: String(lien.id), institutionId: String(lien.institutionId ?? '') },
    // Un même avis renvoyé après une panne remplace le premier à l'écran.
    android: { collapseKey: cle.slice(0, 60), notification: { tag: cle.slice(0, 60) } }, apns: { headers: { 'apns-collapse-id': cle.slice(0, 60) } },
  }));
  if (EMULATEUR) {
    const lot = db.batch();
    messages.forEach((m, i) => lot.set(rs('envois_simules').doc(empreinte(`${cle}|${m.token}`).slice(0, 32)), {
      uid: appareils[i].get('uid'), titre: m.notification.title, corps: m.notification.body, donnees: m.data, le: ts(new Date()), rejete: m.token.startsWith('invalide'),
    }));
    await lot.commit();
    await retirer(appareils.filter((x) => (x.get('jeton') as string).startsWith('invalide')));
    return;
  }
  const r = await getMessaging().sendEach(messages);
  await retirer(appareils.filter((_, i) => ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token'].includes(r.responses[i].error?.code ?? '')));
});
async function retirer(x: FirebaseFirestore.QueryDocumentSnapshot[]) {
  if (!x.length) return;
  const lot = db.batch();
  x.forEach((a) => lot.delete(a.ref));
  await lot.commit();
}
