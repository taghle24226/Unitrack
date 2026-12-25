import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/listes/depot_listes.dart';
import '../../../core/listes/liste_serveur.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/utils/montants.dart';
import '../../../models/fiche.dart';
import '../../../services/pdf_service.dart';
import '../../auth/providers/session_provider.dart';

/// Les plus récents dossiers d'une petite liste de l'établissement. Une liste
/// qui peut grandir utilise [ListeServeur].
AutoDisposeStreamProvider<PageDossiers> recents(String collection) =>
    pageListeProvider(
        (requete: RequeteListe(collection), apres: null, parPage: 50));

/// Dossiers de la personne connectée.
final mesDossiersProvider =
    StreamProvider.autoDispose.family<List<Fiche>, String>((ref, collection) {
  final uid =
      ref.watch(currentUserProvider.select((u) => u.valueOrNull?.uid ?? ''));
  if (uid.isEmpty || ref.watch(institutionIdProvider).isEmpty) {
    return Stream.value(const []);
  }
  return ref
      .watch(depotListesProvider)
      .page(RequeteListe(collection, filtres: {'etudiantId': uid}),
          parPage: 200)
      .map((p) => p.fiches);
});

final dossierEtabProvider = StreamProvider.autoDispose.family<Fiche?, String>(
    (ref, chemin) => ref.watch(institutionIdProvider).isEmpty
        ? Stream.value(null)
        : ref.watch(repositoryProvider).dossier(chemin));

String jourDe(DateTime? d) => d == null ? '' : jourInstant(d);
String momentDe(DateTime? d) => d == null ? '' : dateHeure(d);

/// Certificat, attestation ou carte. Le code et le QR mènent au contrôle
/// public : un document retouché ne correspond plus au registre.
PieceImprimee pieceDocument(Fiche d) => PieceImprimee(
      titre: libelleDocument(d.texte('type')),
      numero: d.texte('numero'),
      emetteurTitre: t('Établissement'),
      emetteur: [d.texte('etablissement')],
      destinataireTitre: t('Étudiant'),
      destinataire: [
        '${d.texte('prenom')} ${d.texte('nom')}',
        t('Matricule {numero}', {'numero': d.texte('matricule')}),
      ],
      demonstration: AppConfig.emulateurs,
      reperes: [
        (t('Année universitaire'), d.texte('annee')),
        (t('Promotion'), d.texte('promoId').replaceAll('_', ' ')),
        (t('Émis le'), jourDe(d.date('emisLe'))),
      ],
      corps: [
        switch (d.texte('type')) {
          'certificat' => t(
              'L\'établissement certifie que cette personne est régulièrement inscrite pour l\'année universitaire {annee}.',
              {'annee': d.texte('annee')}),
          'carte' => t('Carte valable pour l\'année universitaire {annee}.',
              {'annee': d.texte('annee')}),
          _ => t(
              'L\'établissement atteste que cette personne a été inscrite pour l\'année universitaire {annee}.',
              {'annee': d.texte('annee')}),
        },
      ],
      notes: [
        t('Code de vérification : {code}', {'code': d.texte('verification')}),
      ],
      qr: '${AppConfig.adressePublique}${AppRoutes.verifier}?code=${d.texte('verification')}',
    );

/// Reçu d'un encaissement de l'établissement. UniTrack n'y intervient pas.
PieceImprimee pieceRecuFrais(Fiche e, String etablissement) => PieceImprimee(
      titre: t('Reçu'),
      numero: e.texte('recu'),
      emetteurTitre: t('Établissement'),
      emetteur: [etablissement],
      destinataireTitre: t('Étudiant'),
      destinataire: [
        e.texte('nom'),
        t('Matricule {numero}', {'numero': e.texte('matricule')}),
      ],
      demonstration: AppConfig.emulateurs,
      reperes: [
        (t('Reçu le'), jourDe(e.date('le'))),
        (t('Moyen'), libelleMoyenFrais(e.texte('moyen'))),
        if (e.texte('reference').isNotEmpty)
          (t('Référence'), e.texte('reference')),
      ],
      corps: [e.texte('libelle')],
      totaux: [
        (t('Montant'), montantTexte(e.entier('montant'), e.texte('devise'))),
      ],
      notes: [
        if (e.texte('statut') == 'annule')
          t('Encaissement annulé : {motif}', {'motif': e.texte('motif')}),
      ],
    );

String libelleMoyenFrais(String m) => switch (m) {
      'especes' => t('Espèces'),
      'virement' => t('Virement'),
      'cheque' => t('Chèque'),
      _ => m,
    };
