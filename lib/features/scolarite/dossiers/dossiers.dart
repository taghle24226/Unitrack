import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/utils/montants.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../services/pdf_service.dart';
import '../../../services/unitrack_repository.dart';
import '../../auth/providers/session_provider.dart';

/// Collections limitées aux campus d'une délégation.
const _parCampus = {'inscriptions', 'reclamations', 'frais', 'encaissements'};

/// Champ qui date chaque collection, la plus récente d'abord.
const _dates = {
  'candidatures': 'deposeeLe',
  'documents': 'emisLe',
  'reclamations': 'deposeeLe',
  'frais': 'creeLe',
  'encaissements': 'le',
  'clotures': 'le',
  'tickets': 'majLe',
  'acces_support': 'demandeLe',
  'annonces_plateforme': 'publieeLe',
  'journal': 'le',
};

/// Dossiers d'une collection de l'établissement ouvert. [promo] vide : tous.
/// [mien] : seulement ceux de la personne connectée.
final dossiersEtabProvider = StreamProvider.autoDispose
    .family<List<Fiche>, ({String collection, String promo, bool mien})>(
        (ref, q) {
  final uid =
      ref.watch(currentUserProvider.select((u) => u.valueOrNull?.uid ?? ''));
  if (uid.isEmpty || ref.watch(institutionIdProvider).isEmpty) {
    return Stream.value(const []);
  }
  final champ = _dates[q.collection];
  return ref
      .watch(repositoryProvider)
      .dossiers(q.collection,
          egal: {
            if (q.promo.isNotEmpty) 'promoId': q.promo,
            if (q.mien) 'etudiantId': uid,
          },
          parCampus: !q.mien && _parCampus.contains(q.collection))
      .map((l) => l
        ..sort((a, b) => champ == null
            ? '${a.texte('nom')} ${a.texte('prenom')}'.toLowerCase().compareTo(
                '${b.texte('nom')} ${b.texte('prenom')}'.toLowerCase())
            : (b.date(champ) ?? _origine)
                .compareTo(a.date(champ) ?? _origine)));
});

final _origine = DateTime(1970);

({String collection, String promo, bool mien}) tous(String collection,
        [String promo = '']) =>
    (collection: collection, promo: promo, mien: false);

({String collection, String promo, bool mien}) miens(String collection) =>
    (collection: collection, promo: '', mien: true);

final dossierEtabProvider = StreamProvider.autoDispose.family<Fiche?, String>(
    (ref, chemin) => ref.watch(institutionIdProvider).isEmpty
        ? Stream.value(null)
        : ref.watch(repositoryProvider).dossier(chemin));

/// Signale que la liste est coupée, au lieu de laisser croire qu'elle est
/// complète.
List<Widget> avisLimite(int n) => n < UniTrackRepository.limiteDossiers
    ? const []
    : [
        BandeauInfo(t(
            'Les {n} premiers dossiers sont affichés. Choisissez une promotion pour voir les siens.',
            {'n': n})),
        const SizedBox(height: 12),
      ];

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
