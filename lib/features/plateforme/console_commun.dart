import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/montants.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../services/auth_service.dart';
import '../../services/pdf_service.dart';
import '../auth/providers/session_provider.dart';

/// Au-delà, seules les pièces les plus récentes sont chargées ; l'écran le dit.
const limiteConsole = 1000;

/// Largeur utile des pages de la console.
const colonneConsole = 1040.0;

/// Champ qui date chaque collection.
const _dates = {
  'offres': 'ordre',
  'demandes': 'creeLe',
  'devis': 'creeLe',
  'contrats': 'creeLe',
  'factures': 'emiseLe',
  'paiements': 'declareLe',
  'avoirs': 'creeLe',
  'remboursements': 'creeLe',
  'courriels': 'creeLe',
  'annonces': 'publieeLe',
  'journal': 'le',
  'equipe': 'email',
};

final _compte = Provider(
    (ref) => ref.watch(currentUserProvider.select((u) => u.valueOrNull?.uid)));

/// Collection de la plateforme, la plus récente d'abord. Les règles refusent
/// la lecture sans la permission et le second facteur.
final consoleListeProvider =
    StreamProvider.autoDispose.family<List<Fiche>, String>((ref, collection) {
  if (ref.watch(_compte) == null) return Stream.value(const []);
  final champ = _dates[collection]!;
  return ref
      .watch(firestoreProvider)
      .collection('plateforme/v1/$collection')
      .orderBy(champ, descending: champ != 'ordre' && champ != 'email')
      .limit(limiteConsole)
      .snapshots()
      .map((s) => [for (final d in s.docs) Fiche(d.id, d.data())]);
});

final consoleFicheProvider = StreamProvider.autoDispose.family<Fiche?, String>(
    (ref, chemin) => ref.watch(_compte) == null
        ? Stream.value(null)
        : ref
            .watch(firestoreProvider)
            .doc(chemin)
            .snapshots()
            .map((d) => d.data() == null ? null : Fiche(d.id, d.data()!)));

final consoleEtablissementsProvider = StreamProvider.autoDispose<List<Fiche>>(
    (ref) => ref.watch(_compte) == null
        ? Stream.value(const [])
        : ref
            .watch(firestoreProvider)
            .collection('institutions')
            .snapshots()
            .map((s) => [for (final d in s.docs) Fiche(d.id, d.data())]..sort(
                (a, b) => a
                    .texte('nom')
                    .toLowerCase()
                    .compareTo(b.texte('nom').toLowerCase()))));

/// Contenu d'une collection propre à un établissement que l'équipe peut lire.
final consoleSousListeProvider = StreamProvider.autoDispose
    .family<List<Fiche>, ({String chemin, String tri, bool croissant})>(
        (ref, c) => ref.watch(_compte) == null
            ? Stream.value(const [])
            : ref
                .watch(firestoreProvider)
                .collection(c.chemin)
                .orderBy(c.tri, descending: !c.croissant)
                .limit(200)
                .snapshots()
                .map((s) => [for (final d in s.docs) Fiche(d.id, d.data())]));

/// La console n'accepte qu'une session ouverte avec deux facteurs.
final secondFacteurProvider =
    FutureProvider.autoDispose<({bool session, bool inscrit})>((ref) async {
  ref.watch(_compte);
  final auth = ref.watch(authServiceProvider);
  final session = await auth.sessionDeuxFacteurs();
  return (session: session, inscrit: session || await auth.aSecondFacteur());
});

String jourTexte(DateTime? d) => d == null ? '' : jourInstant(d);
String momentTexte(DateTime? d) => d == null ? '' : dateHeure(d);

/// « 12 000 MRU · 300 EUR ». Les devises ne sont jamais additionnées.
String parDevise(Object? valeurs) {
  if (valeurs is! Map || valeurs.isEmpty) return '—';
  final cles = valeurs.keys.map((c) => '$c').toList()..sort();
  return [
    for (final d in cles) montantTexte((valeurs[d] as num).round(), d),
  ].join('\n');
}

/// Cadre d'une page de la console : titre, second facteur, contenu.
class PageConsole extends ConsumerWidget {
  final String titre;
  final List<Widget>? actions;
  final Widget? boutonFlottant;
  final bool racine;
  final Widget Function(BuildContext) contenu;
  const PageConsole(
      {super.key,
      required this.titre,
      required this.contenu,
      this.actions,
      this.racine = false,
      this.boutonFlottant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facteur = ref.watch(secondFacteurProvider);
    final ouvert = facteur.valueOrNull?.session ?? false;
    return PageListe(
      titre: titre,
      accueil: AppRoutes.console,
      racine: racine,
      actions: ouvert ? actions : null,
      boutonFlottant: ouvert ? boutonFlottant : null,
      body: VueAsync(
        valeur: facteur,
        reessayer: () => ref.invalidate(secondFacteurProvider),
        contenu: (f) => f.session
            ? Builder(builder: contenu)
            : _DeuxiemeFacteur(inscrit: f.inscrit),
      ),
    );
  }
}

/// Demande, ou met en place, la double authentification.
class _DeuxiemeFacteur extends ConsumerStatefulWidget {
  final bool inscrit;
  const _DeuxiemeFacteur({required this.inscrit});

  @override
  ConsumerState<_DeuxiemeFacteur> createState() => _DeuxiemeFacteurState();
}

class _DeuxiemeFacteurState extends ConsumerState<_DeuxiemeFacteur> {
  final _code = TextEditingController();
  PreparationTotp? _preparation;
  bool _envoi = false;
  String? _erreur;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _faire(Future<void> Function() operation) async {
    if (_envoi) return;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await operation();
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(e));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  Future<void> _confirmer() async {
    if (await confirmerIdentite(context)) ref.invalidate(secondFacteurProvider);
  }

  Future<void> _preparer() async {
    if (!await confirmerIdentite(context)) return;
    await _faire(() async {
      final p = await ref.read(authServiceProvider).preparerSecondFacteur();
      if (mounted) setState(() => _preparation = p);
    });
  }

  Future<void> _activer() => _faire(() async {
        await ref
            .read(authServiceProvider)
            .activerSecondFacteur(_preparation!, _code.text.trim());
        if (!mounted) return;
        setState(() => _preparation = null);
        ref.invalidate(secondFacteurProvider);
      });

  @override
  Widget build(BuildContext context) {
    final p = _preparation;
    return ListView(
      padding: margesPage(context, sousBarre: true, colonne: 480),
      children: [
        const SizedBox(height: 24),
        EtatVide(
          icone: Icons.verified_user_rounded,
          titre: t('Double authentification requise'),
          message: widget.inscrit
              ? t('Confirmez votre mot de passe et votre second facteur pour ouvrir la console.')
              : t('La console donne accès à tous les établissements. Ajoutez une application d\'authentification à votre compte.'),
        ),
        const SizedBox(height: 16),
        if (_erreur != null) ...[
          BandeauErreur(_erreur!),
          const SizedBox(height: 16),
        ],
        if (p == null)
          GradientButton(
            label: widget.inscrit
                ? t('Confirmer mon identité')
                : t('Configurer l\'application'),
            chargement: _envoi,
            onPressed: widget.inscrit ? _confirmer : _preparer,
          )
        else ...[
          Text(
              t('1. Scannez ce code avec votre application d\'authentification, ou recopiez la clé.'),
              style: TextStyle(color: context.textSecondaryColor)),
          const SizedBox(height: 12),
          Center(
            child: ColoredBox(
              color: Colors.white,
              child: QrImageView(
                  data: p.adresse,
                  size: 180,
                  semanticsLabel: t('Code à scanner')),
            ),
          ),
          const SizedBox(height: 8),
          SelectableText(p.cle, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText:
                    t('2. Code à 6 chiffres affiché par l\'application')),
          ),
          const SizedBox(height: 16),
          GradientButton(
              label: t('Activer'), chargement: _envoi, onPressed: _activer),
        ],
      ],
    );
  }
}

/// Deux colonnes sur grand écran, une seule ailleurs.
class DeuxColonnes extends StatelessWidget {
  final List<Widget> gauche, droite;
  const DeuxColonnes({super.key, required this.gauche, required this.droite});

  @override
  Widget build(BuildContext context) {
    List<Widget> espacer(List<Widget> l) => [
          for (final w in l) ...[w, const SizedBox(height: 14)],
        ];
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 820) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: espacer([...gauche, ...droite]));
      }
      Widget colonne(List<Widget> l) => Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: espacer(l)));
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        colonne(gauche),
        const SizedBox(width: 14),
        colonne(droite),
      ]);
    });
  }
}

/// Carte contenant une courte liste, avec son état vide.
class CarteListe extends StatelessWidget {
  final String titre;
  final String vide;
  final List<Widget> lignes;
  final Widget? action;
  const CarteListe(
      {super.key,
      required this.titre,
      required this.lignes,
      required this.vide,
      this.action});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TitreSection(titre, action: action),
          const SizedBox(height: 8),
          if (lignes.isEmpty)
            Text(vide,
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
          for (final l in lignes) ...[l, const SizedBox(height: 8)],
        ],
      );
}

// ── Pièces commerciales ──────────────────────────────────────────────────────

List<String> _client(Fiche f) => [
      f.texte('client.etablissement'),
      f.texte('client.contact'),
      [f.texte('client.ville'), f.texte('client.pays')]
          .where((x) => x.isNotEmpty)
          .join(', '),
      f.texte('client.email'),
    ];

List<String> _societe(Fiche s) => [
      s.texte('nom').isEmpty ? 'UniTrack' : s.texte('nom'),
      s.texte('adresse'),
      s.texte('pays'),
      s.texte('email'),
      s.texte('telephone'),
      s.texte('identifiant'),
    ];

/// Coordonnées bancaires, seulement si le propriétaire les a renseignées.
List<String> _banque(Fiche s) => [
      if (s.texte('compte').isNotEmpty)
        t('Règlement par virement : {banque}, compte {compte}.',
            {'banque': s.texte('banque'), 'compte': s.texte('compte')}),
      s.texte('mentions'),
    ];

List<List<String>> _lignes(Fiche f, String devise) => [
      for (final l in f.fiches('lignes'))
        [
          l.texte('libelle'),
          l.texte('quantite'),
          montantTexte(l.entier('prixUnitaire'), devise),
          montantTexte(l.entier('montant'), devise),
        ],
    ];

List<String> _colonnes() =>
    [t('Désignation'), t('Quantité'), t('Prix unitaire'), t('Montant')];

PieceImprimee pieceDevis(Fiche d, Fiche societe) {
  final devise = d.texte('devise');
  return PieceImprimee(
    titre: t('Devis'),
    numero: d.texte('numero'),
    emetteurTitre: t('Émetteur'),
    emetteur: _societe(societe),
    destinataireTitre: t('Client'),
    destinataire: _client(d),
    demonstration: d.oui('demonstration'),
    reperes: [
      (t('Date'), jourTexte(d.date('creeLe'))),
      (t('Valable jusqu\'au'), jourTexte(d.date('valableJusquau'))),
      (t('Offre'), d.texte('offre.nom')),
      (t('Durée'), t('{n} mois', {'n': d.entier('dureeMois')})),
      (t('Étudiants inclus'), d.texte('quotas.etudiants')),
      (t('Campus inclus'), d.texte('quotas.campus')),
      (t('Accepté par'), d.texte('signataire')),
    ],
    colonnes: _colonnes(),
    lignes: _lignes(d, devise),
    totaux: [(t('Total'), montantTexte(d.entier('total'), devise))],
    notes: [d.texte('conditions'), ..._banque(societe)],
  );
}

PieceImprimee pieceFacture(Fiche f) {
  final devise = f.texte('devise');
  final emetteur = f.sous('emetteur');
  String m(String champ) => montantTexte(f.entier(champ), devise);
  return PieceImprimee(
    titre: t('Facture'),
    numero: f.texte('numero'),
    emetteurTitre: t('Émetteur'),
    emetteur: _societe(emetteur),
    destinataireTitre: t('Client'),
    destinataire: _client(f),
    demonstration: f.oui('demonstration'),
    reperes: [
      (t('Date'), jourTexte(f.date('emiseLe'))),
      (t('Échéance'), jourTexte(f.date('echeance'))),
      (t('Bon de commande'), f.texte('bonCommande')),
    ],
    colonnes: _colonnes(),
    lignes: _lignes(f, devise),
    totaux: [
      (t('Total'), m('total')),
      if (f.entier('credite') > 0) (t('Avoirs'), m('credite')),
      if (f.entier('paye') > 0) (t('Réglé'), m('paye')),
      if (f.entier('rembourse') > 0) (t('Remboursé'), m('rembourse')),
      (
        f.entier('solde') < 0 ? t('Trop-perçu') : t('Reste à régler'),
        montantTexte(f.entier('solde').abs(), devise)
      ),
    ],
    notes: _banque(emetteur),
  );
}

PieceImprimee pieceRecu(Fiche p, Fiche facture) => PieceImprimee(
      titre: t('Reçu'),
      numero: p.texte('recu'),
      emetteurTitre: t('Émetteur'),
      emetteur: _societe(facture.sous('emetteur')),
      destinataireTitre: t('Reçu de'),
      destinataire: _client(facture),
      demonstration: p.oui('demonstration'),
      reperes: [
        (t('Date'), jourTexte(p.date('valideLe'))),
        (t('Facture'), facture.texte('numero')),
        (t('Moyen'), libelleMoyen(p.texte('moyen'))),
        (t('Référence'), p.texte('reference')),
      ],
      totaux: [
        (
          t('Montant reçu'),
          montantTexte(p.entier('montant'), p.texte('devise'))
        ),
      ],
    );

PieceImprimee pieceAvoir(Fiche a, Fiche facture) => PieceImprimee(
      titre: t('Avoir'),
      numero: a.texte('numero'),
      emetteurTitre: t('Émetteur'),
      emetteur: _societe(facture.sous('emetteur')),
      destinataireTitre: t('Client'),
      destinataire: _client(facture),
      demonstration: a.oui('demonstration'),
      reperes: [
        (t('Date'), jourTexte(a.date('creeLe'))),
        (t('Facture'), a.texte('factureNumero')),
        (t('Motif'), a.texte('motif')),
      ],
      totaux: [
        (t('Montant'), montantTexte(a.entier('montant'), a.texte('devise'))),
      ],
    );

String libelleMoyen(String moyen) => switch (moyen) {
      'virement' => t('Virement bancaire'),
      'especes' => t('Espèces'),
      'cheque' => t('Chèque'),
      'simulateur' => t('Simulateur de démonstration'),
      _ => moyen,
    };

String libelleRetard(String retard) => switch (retard) {
      'lectureSeule' =>
        t('Lecture seule après le délai de grâce, export toujours possible'),
      _ => t('Continuité pédagogique : l\'accès n\'est jamais réduit seul'),
    };

String libelleDemarrage(String d) => switch (d) {
      'bonCommande' => t('Dès le bon de commande validé'),
      _ => t('Au règlement complet'),
    };

/// Demandes d'assistance de tous les établissements. L'identifiant porte aussi
/// celui de l'établissement : « uni-a/ticket ».
final consoleTicketsProvider = StreamProvider.autoDispose<List<Fiche>>((ref) =>
    ref.watch(_compte) == null
        ? Stream.value(const [])
        : ref
            .watch(firestoreProvider)
            .collectionGroup('tickets')
            .orderBy('majLe', descending: true)
            .limit(limiteConsole)
            .snapshots()
            .map((s) => [
                  for (final d in s.docs)
                    Fiche('${d.reference.parent.parent!.id}/${d.id}', d.data()),
                ]));

/// Identifie une opération : la renvoyer après une coupure ne la répète pas.
String cleUnique() {
  final alea = Random.secure();
  return List.generate(
          20, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[alea.nextInt(36)])
      .join();
}

/// Adresse complète d'une page de l'application, pour un message.
String lienPublic(String chemin) => '${AppConfig.adressePublique}$chemin';
