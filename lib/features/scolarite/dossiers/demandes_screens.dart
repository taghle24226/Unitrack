import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/listes/liste_serveur.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/logo.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/fiche.dart';
import 'dossiers.dart';
import 'etudiants_screen.dart';

/// Contenu d'un panneau de lecture, avec ses actions.
Future<void> ouvrirDossier(BuildContext context, List<Widget> enfants) =>
    ouvrirPanneau<void>(
      context,
      (context) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
        children: enfants,
      ),
    );

class CandidaturesScreen extends ConsumerWidget {
  const CandidaturesScreen({super.key});

  Future<void> _statuer(BuildContext context, Fiche c, String decision) =>
      ouvrirFormulaire(
        context,
        titre: switch (decision) {
          'admise' => t('Admettre {nom} ?',
              {'nom': '${c.texte('prenom')} ${c.texte('nom')}'}),
          'complement' => t('Demander un complément'),
          _ => t('Refuser cette candidature ?'),
        },
        message: decision == 'admise'
            ? t('Un matricule est attribué et une invitation est préparée.')
            : t('Le motif est conservé dans le dossier.'),
        champs: (_) => [
          if (decision != 'admise')
            ChampTexte('motif', t('Motif'), max: 1000, lignes: 3),
        ],
        bouton: switch (decision) {
          'admise' => t('Admettre'),
          'complement' => t('Demander'),
          _ => t('Refuser'),
        },
        danger: decision == 'refusee',
        action: 'candidature.statuer',
        donnees: (v) => {
          'candidatureId': c.id,
          'decision': decision,
          'motif': v['motif'] ?? '',
        },
        succes: t('Décision enregistrée'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = SourceListe('candidatures', RequeteListe('candidatures'), [
      FiltreServeur('statut', t('État'), [
        for (final s in ['deposee', 'complement', 'admise', 'refusee'])
          (s, etatAffiche(s).$1),
      ]),
      FiltreServeur('filiere', t('Filière'), [
        for (final f
            in ref.watch(filieresProvider).valueOrNull ?? const <Filiere>[])
          (f.code, f.label),
      ]),
    ]);
    return PageListe(
      titre: t('Candidatures'),
      accueil: AppRoutes.dashboardScolarite,
      actions: [
        BoutonExport(
          nom: 'candidatures',
          colonnes: [
            t('Nom'), t('Prénom'), t('Email'), t('Téléphone'), //
            t('Filière'), t('Niveau'), t('État'), t('Reçue le'),
          ],
          lignes: () async => [
            for (final c in await source.exporter(ref))
              [
                c.texte('nom'), c.texte('prenom'), c.texte('email'), //
                c.texte('telephone'), c.texte('filiere'), c.texte('niveau'),
                etatAffiche(c.texte('statut')).$1, jourDe(c.date('deposeeLe')),
              ],
          ],
        ),
      ],
      body: ListeServeur(
        source: source,
        vide: EtatVide(
            icone: Icons.how_to_reg_rounded,
            titre: t('Aucune candidature'),
            message: t(
                'Partagez le code de votre établissement : les candidats déposent leur dossier en ligne.')),
        ligne: (context, c) {
          final ouverte =
              const ['deposee', 'complement'].contains(c.texte('statut'));
          return LigneDonnee(
            icone: Icons.person_outline_rounded,
            titre: '${c.texte('nom')} ${c.texte('prenom')}',
            detail:
                '${c.texte('filiere')} ${c.texte('niveau')} · ${jourDe(c.date('deposeeLe'))}',
            etiquettes: [EtiquetteEtat(c.texte('statut'))],
            onTap: () => ouvrirDossier(context, [
              CarteInfos(
                titre: '${c.texte('prenom')} ${c.texte('nom')}',
                lignes: [
                  (t('Dossier'), c.id.substring(0, 8).toUpperCase()),
                  (t('Email'), c.texte('email')),
                  (t('Téléphone'), c.texte('telephone')),
                  (
                    t('Promotion'),
                    '${c.texte('filiere')} ${c.texte('niveau')}'
                  ),
                  (t('Parcours'), c.texte('message')),
                  (t('Matricule'), c.texte('matricule')),
                  (t('Motif'), c.texte('motif')),
                ],
                actions: [
                  if (ouverte)
                    for (final (d, label) in [
                      ('admise', t('Admettre')),
                      ('complement', t('Demander un complément')),
                      ('refusee', t('Refuser')),
                    ])
                      d == 'admise'
                          ? FilledButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _statuer(context, c, d);
                              },
                              child: Text(label))
                          : OutlinedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _statuer(context, c, d);
                              },
                              child: Text(label)),
                ],
              ),
            ]),
          );
        },
      ),
    );
  }
}

class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageListe(
        titre: t('Documents'),
        accueil: AppRoutes.dashboardScolarite,
        boutonFlottant: FloatingActionButton.extended(
            onPressed: () => emettreDocument(context),
            icon: const Icon(Icons.note_add_rounded),
            label: Text(t('Émettre'))),
        body: ListeServeur(
          source: SourceListe('documents', RequeteListe('documents'), [
            FiltreServeur('type', t('Document'), [
              for (final x in ['certificat', 'attestation', 'carte'])
                (x, libelleDocument(x)),
            ]),
          ]),
          vide: EtatVide(
              icone: Icons.description_rounded,
              titre: t('Aucun document émis')),
          ligne: (context, d) => LigneDocument(d,
              annuler: d.texte('statut') == 'valide'
                  ? () => ouvrirFormulaire(
                        context,
                        titre: t('Annuler ce document ?'),
                        message: t(
                            'La page de vérification le signalera comme annulé.'),
                        champs: (_) =>
                            [ChampTexte('motif', t('Motif'), max: 300)],
                        bouton: t('Annuler le document'),
                        danger: true,
                        action: 'document.annuler',
                        donnees: (v) =>
                            {'documentId': d.id, 'motif': v['motif']},
                        succes: t('Document annulé'),
                      )
                  : null),
        ),
      );
}

class LigneDocument extends ConsumerWidget {
  final Fiche d;
  final VoidCallback? annuler;
  const LigneDocument(this.d, {super.key, this.annuler});

  @override
  Widget build(BuildContext context, WidgetRef ref) => LigneDonnee(
        icone: Icons.description_rounded,
        titre: '${libelleDocument(d.texte('type'))} ${d.texte('numero')}',
        detail:
            '${d.texte('prenom')} ${d.texte('nom')} · ${d.texte('annee')} · ${jourDe(d.date('emisLe'))}',
        etiquettes: [
          if (d.texte('statut') != 'valide') EtiquetteEtat(d.texte('statut')),
        ],
        action: Row(mainAxisSize: MainAxisSize.min, children: [
          if (d.texte('statut') == 'valide')
            Builder(
              builder: (b) => IconButton(
                  tooltip: t('Télécharger le PDF'),
                  onPressed: () =>
                      partagerPiece(b, pieceDocument(d), logo: lireLogo(ref)),
                  icon: const Icon(Icons.picture_as_pdf_rounded)),
            ),
          if (annuler != null)
            IconButton(
                tooltip: t('Annuler le document'),
                onPressed: annuler,
                icon: Icon(Icons.block_rounded,
                    color: context.encre(AppColors.danger))),
        ]),
      );
}

String libelleObjet(String o) => switch (o) {
      'note' => t('Note'),
      'resultat' => t('Résultat'),
      'absence' => t('Absence'),
      'document' => t('Document'),
      _ => t('Autre'),
    };

class ReclamationsScreen extends ConsumerWidget {
  const ReclamationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PageListe(
        titre: t('Réclamations'),
        accueil: AppRoutes.dashboardScolarite,
        body: ListeServeur(
          source: SourceListe('reclamations', RequeteListe('reclamations'), [
            FiltreServeur('statut', t('État'), [
              for (final s in ['ouverte', 'acceptee', 'rejetee'])
                (s, etatAffiche(s).$1),
            ]),
            FiltreServeur('objet', t('Objet'), [
              for (final o in [
                'note', 'resultat', 'absence', 'document', 'autre' //
              ])
                (o, libelleObjet(o)),
            ]),
          ]),
          vide: EtatVide(
              icone: Icons.feedback_rounded, titre: t('Aucune réclamation')),
          ligne: (context, r) => LigneDonnee(
            icone: Icons.feedback_rounded,
            titre:
                '${r.texte('etudiantNom')} · ${libelleObjet(r.texte('objet'))}',
            detail: r.texte('texte'),
            etiquettes: [EtiquetteEtat(r.texte('statut'))],
            onTap: () => ouvrirDossier(context, [
              DetailReclamation(r, actions: [
                if (r.texte('statut') == 'ouverte')
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      ouvrirFormulaire(
                        context,
                        titre: t('Répondre à la réclamation'),
                        message: t(
                            'La réponse ne change aucune note. Une rectification passe par la publication des résultats.'),
                        champs: (_) => [
                          ChampChoix('statut', t('Décision'), options: [
                            for (final s in ['acceptee', 'rejetee'])
                              (s, etatAffiche(s).$1),
                          ]),
                          ChampTexte('reponse', t('Réponse à l\'étudiant'),
                              max: 3000, lignes: 5),
                        ],
                        bouton: t('Répondre'),
                        action: 'reclamation.traiter',
                        donnees: (v) => {'reclamationId': r.id, ...v},
                        succes: t('Réponse envoyée'),
                      );
                    },
                    child: Text(t('Répondre')),
                  ),
              ]),
            ]),
          ),
        ),
      );
}

class DetailReclamation extends StatelessWidget {
  final Fiche r;
  final List<Widget> actions;
  const DetailReclamation(this.r, {super.key, this.actions = const []});

  @override
  Widget build(BuildContext context) => CarteInfos(
        titre: libelleObjet(r.texte('objet')),
        lignes: [
          (t('État'), etatAffiche(r.texte('statut')).$1),
          (t('Étudiant'), r.texte('etudiantNom')),
          (t('Référence'), r.texte('reference')),
          (t('Déposée le'), jourDe(r.date('deposeeLe'))),
          (t('Message'), r.texte('texte')),
          (t('Réponse'), r.texte('reponse')),
        ],
        actions: actions,
      );
}
