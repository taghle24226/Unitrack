import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/listes/fil_pagine.dart';
import '../../../core/providers/contexte_provider.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../models/fiche.dart';
import '../../../models/user_model.dart';
import '../../auth/providers/session_provider.dart';
import '../data/depot_reseau.dart';

export '../data/depot_reseau.dart' show ListeReseau, Tranche;

/// Les deux côtés d'un échange. Le même écran sert aux deux.
enum Cote {
  enseignant,
  etablissement;

  bool get recrute => this == etablissement;
  Cote get autre => recrute ? enseignant : etablissement;
}

/// Côté de l'espace ouvert.
final coteProvider = Provider<Cote>((ref) => ref.watch(currentUserProvider
        .select((u) => u.valueOrNull?.role == UserRole.enseignant))
    ? Cote.enseignant
    : Cote.etablissement);

final depotReseauProvider =
    Provider((ref) => DepotReseau(ref.watch(firestoreProvider)));

/// Compte connecté, avec ou sans établissement ouvert.
final _uidProvider = Provider<String>((ref) =>
    ref.watch(currentUserProvider.select((u) => u.valueOrNull?.uid ?? '')));

/// Profil professionnel de l'enseignant ; `null` tant qu'il n'a pas ouvert son
/// espace. Il suit la personne, pas l'établissement.
final profilReseauProvider = StreamProvider.autoDispose<Fiche?>((ref) {
  final uid = ref.watch(_uidProvider);
  return uid.isEmpty
      ? Stream.value(null)
      : ref.watch(depotReseauProvider).document('profils/$uid');
});

/// Réglages du réseau : ouverture, limites des CV, analyse disponible.
final etatReseauProvider = FutureProvider.autoDispose<Fiche>((ref) async {
  ref.watch(_uidProvider);
  return Fiche(
      '', await ref.watch(backendProvider).appeler('reseau.etat', const {}));
});

// ── Listes ───────────────────────────────────────────────────────────────────

const _pas = 60;

/// Longueur demandée de chaque liste ; « Charger les suivants » l'augmente.
final longueurListeProvider =
    StateProvider.autoDispose.family<int, ListeReseau>((ref, _) => _pas);

void allonger(WidgetRef ref, ListeReseau l) =>
    ref.read(longueurListeProvider(l).notifier).state += _pas;

final listeReseauProvider =
    StreamProvider.autoDispose.family<Tranche, ListeReseau>((ref, liste) {
  final uid = ref.watch(_uidProvider);
  if (uid.isEmpty) return Stream.value((elements: const [], encore: false));
  final cles = liste == ListeReseau.offresDomaine
      ? ref.watch(profilReseauProvider.select(
          (p) => (p.valueOrNull?.textes('cles') ?? const []).join('\n')))
      : '';
  final campus = ref.watch(currentUserProvider
      .select((u) => (u.valueOrNull?.campus ?? const []).join('\n')));
  return ref.watch(depotReseauProvider).lire(
      liste,
      (
        uid: uid,
        institution: ref.watch(institutionIdProvider),
        campus: campus.isEmpty ? const [] : campus.split('\n'),
        cles: cles.isEmpty ? const [] : cles.split('\n'),
      ),
      ref.watch(longueurListeProvider(liste)));
});

/// Offres sauvegardées ou écartées, par identifiant.
final marquesProvider = Provider.autoDispose<Map<String, Fiche>>((ref) => {
      for (final m in ref
              .watch(listeReseauProvider(ListeReseau.mesMarques))
              .valueOrNull
              ?.elements ??
          const <Fiche>[])
        m.id: m,
    });

// ── Détails ──────────────────────────────────────────────────────────────────

/// Un document, pour ceux qu'il concerne.
///
/// Les règles le vérifient déjà en ligne. Mais le cache du téléphone est commun
/// aux comptes qui s'y succèdent : sans réseau, un ancien lien y retrouverait
/// la discussion d'une autre personne.
AutoDisposeStreamProviderFamily<Fiche?, String> _document(String collection,
        bool Function(Fiche f, String uid, String institution) concerne) =>
    StreamProvider.autoDispose.family<Fiche?, String>((ref, id) {
      final uid = ref.watch(_uidProvider);
      final institution = ref.watch(institutionIdProvider);
      return ref.watch(depotReseauProvider).document('$collection/$id').map(
          (f) => f == null || id.contains('/') || concerne(f, uid, institution)
              ? f
              : null);
    });

bool _chezMoi(Fiche f, String uid, String institution) =>
    f.texte('uid') == uid || f.texte('institutionId') == institution;

final offreProvider = _document('offres', _chezMoi);

/// Un fil, ou l'une de ses pièces : « filId/propositions/id ».
final filProvider = _document(
    'fils',
    (f, uid, _) =>
        f.texte('enseignantId') == uid || f.textes('recruteurs').contains(uid));
final missionProvider = _document('engagements', _chezMoi);
final partageProvider = _document('partages', _chezMoi);
final candidatureProvider = _document(
    'candidatures',
    (c, uid, _) =>
        c.texte('uid') == uid || c.textes('recruteurs').contains(uid));

/// Offre vue par un enseignant, avec ce qui correspond à ses disponibilités.
final detailOffreProvider =
    FutureProvider.autoDispose.family<Fiche, String>((ref, id) async {
  ref.watch(_uidProvider);
  return Fiche(
      id, await ref.watch(backendProvider).appeler('reseau.offre', {'id': id}));
});

/// Fiche d'un enseignant disponible, à jour même depuis une vieille alerte.
final detailEnseignantProvider = FutureProvider.autoDispose
    .family<Fiche, String>((ref, id) async => Fiche(
        id,
        await ref.watch(backendProvider).appeler('recrutement.disponibilite',
            {'institutionId': ref.watch(institutionIdProvider), 'id': id})));

/// Contexte d'un fil : étape, offre, note interne, favori.
final detailFilProvider =
    FutureProvider.autoDispose.family<Fiche, String>((ref, id) async {
  ref.watch(_uidProvider);
  // Une étape franchie ou une note changée se relit.
  ref.watch(
      candidatureProvider(id).select((c) => c.valueOrNull?.texte('etat')));
  return Fiche(
      id, await ref.watch(backendProvider).appeler('fil.lire', {'filId': id}));
});

final messagesFilProvider =
    Provider.autoDispose.family<FilPagine, String>((ref, id) {
  ref.watch(_uidProvider);
  final fil = ref.watch(depotReseauProvider).messages(id);
  ref.onDispose(fil.fermer);
  return fil;
});
final etatMessagesProvider = StreamProvider.autoDispose.family<EtatFil, String>(
    (ref, id) => ref.watch(messagesFilProvider(id)).etats);

/// Derniers messages lus, par fil. Un état par personne.
final lusProvider = StreamProvider.autoDispose<Map<String, int>>((ref) {
  final uid = ref.watch(_uidProvider);
  return uid.isEmpty
      ? Stream.value(const {})
      : ref
          .watch(depotReseauProvider)
          .collection('boites/$uid/fils')
          .map((l) => {for (final f in l) f.id: f.entier('lus')});
});

final heuresMissionProvider =
    StreamProvider.autoDispose.family<Map<String, Fiche>, String>((ref, id) {
  ref.watch(_uidProvider);
  return ref
      .watch(depotReseauProvider)
      .collection('engagements/$id/heures_vacation')
      .map((l) => {for (final h in l) h.id: h});
});

final accesPartageProvider = StreamProvider.autoDispose
    .family<List<Fiche>, String>((ref, id) =>
        ref.watch(depotReseauProvider).collection('partages/$id/acces'));

// ── Avis ─────────────────────────────────────────────────────────────────────

final avisProvider = StreamProvider.autoDispose<List<Fiche>>((ref) {
  final uid = ref.watch(_uidProvider);
  return uid.isEmpty
      ? Stream.value(const [])
      : ref.watch(depotReseauProvider).avis(uid);
});

// ── Mois et agenda ───────────────────────────────────────────────────────────

/// Relevé d'un mois « 2026-10 », du côté ouvert.
final releveProvider =
    FutureProvider.autoDispose.family<Fiche, String>((ref, mois) async {
  final recrute = ref.watch(coteProvider).recrute;
  final serveur = ref.watch(backendProvider);
  return Fiche(
      mois,
      recrute
          ? await serveur.appeler('recrutement.heures', {
              'institutionId': ref.watch(institutionIdProvider),
              'mois': mois,
            })
          : await serveur.appeler('reseau.heures', {'mois': mois}));
});

final bordProvider = FutureProvider.autoDispose<Fiche>((ref) async => Fiche(
    '',
    await ref.watch(backendProvider).appeler('recrutement.bord',
        {'institutionId': ref.watch(institutionIdProvider)})));

/// Agenda privé, tous établissements réunis. Jamais montré à un établissement.
final agendaPriveProvider = FutureProvider.autoDispose
    .family<Fiche, ({String du, String au})>((ref, p) async {
  ref.watch(_uidProvider);
  return Fiche(
      '',
      await ref
          .watch(backendProvider)
          .appeler('agenda.lire', {'du': p.du, 'au': p.au}));
});
