import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/utils/montants.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/logo.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../scolarite/dossiers/demandes_screens.dart';
import '../../scolarite/dossiers/dossiers.dart';
import '../../scolarite/dossiers/frais_screen.dart';

/// Services administratifs de l'étudiant : réclamations, documents et, si
/// l'établissement les suit ici, frais de scolarité. Rien ne s'y paie.
class DemarchesScreen extends ConsumerStatefulWidget {
  const DemarchesScreen({super.key});

  @override
  ConsumerState<DemarchesScreen> createState() => _DemarchesScreenState();
}

class _DemarchesScreenState extends ConsumerState<DemarchesScreen> {
  String _vue = 'reclamations';

  Future<void> _reclamer() => ouvrirFormulaire(
        context,
        titre: t('Déposer une réclamation'),
        message: t(
            'Seuls les responsables de votre établissement la lisent. Vous suivez la réponse ici.'),
        champs: (_) => [
          ChampChoix('objet', t('Objet'), options: [
            for (final o in [
              'note',
              'resultat',
              'absence',
              'document',
              'autre'
            ])
              (o, libelleObjet(o)),
          ]),
          ChampTexte('reference', t('Matière ou document concerné'),
              requis: false),
          ChampTexte('texte', t('Votre demande'), lignes: 5, max: 3000),
        ],
        bouton: t('Envoyer'),
        action: 'reclamation.deposer',
        donnees: (v) => v,
        succes: t('Réclamation envoyée'),
      );

  @override
  Widget build(BuildContext context) {
    final etab = ref.watch(etablissementProvider).valueOrNull;
    final frais = etab?.fraisActifs ?? false;
    final vue = _vue == 'frais' && !frais ? 'reclamations' : _vue;
    final source =
        dossiersEtabProvider(miens(vue == 'recus' ? 'encaissements' : vue));
    return PageListe(
      titre: t('Mes démarches'),
      accueil: AppRoutes.dashboardEtudiant,
      boutonFlottant: vue != 'reclamations'
          ? null
          : FloatingActionButton.extended(
              onPressed: _reclamer,
              icon: const Icon(Icons.add_comment_rounded),
              label: Text(t('Réclamation'))),
      body: VueAsync(
        valeur: ref.watch(source),
        reessayer: () => ref.invalidate(source),
        contenu: (l) => ListeDonnees<Fiche>(
          key: ValueKey(vue),
          cle: 'demarches-$vue',
          elements: l,
          entete: [
            ChoixPastilles<String>(
              options: [
                ('reclamations', t('Réclamations')),
                ('documents', t('Documents')),
                if (frais) ('frais', t('Frais')),
                if (frais) ('recus', t('Reçus')),
              ],
              valeur: vue,
              onChange: (v) => setState(() => _vue = v),
            ),
            const SizedBox(height: 12),
            if (vue == 'frais') ...[
              BandeauInfo(t(
                  'Ces frais se règlent auprès de votre établissement. UniTrack ne vous demande jamais de paiement.')),
              const SizedBox(height: 12),
            ],
          ],
          texte: (f) =>
              '${f.texte('reference')} ${f.texte('texte')} ${f.texte('numero')} ${f.texte('libelle')} ${f.texte('recu')}',
          vide: switch (vue) {
            'documents' => EtatVide(
                icone: Icons.description_rounded,
                titre: t('Aucun document'),
                message: t(
                    'Vos certificats et attestations apparaîtront ici dès leur émission.')),
            'frais' => EtatVide(
                icone: Icons.payments_rounded, titre: t('Aucun échéancier')),
            'recus' =>
              EtatVide(icone: Icons.receipt_rounded, titre: t('Aucun reçu')),
            _ => EtatVide(
                icone: Icons.feedback_rounded,
                titre: t('Aucune réclamation'),
                message: t(
                    'Une note ou une absence vous semble inexacte ? Écrivez à votre établissement.')),
          },
          ligne: (context, f) => switch (vue) {
            'documents' => LigneDocument(f),
            'frais' => LigneDonnee(
                icone: Icons.payments_rounded,
                titre: f.texte('libelle'),
                detail: f.texte('annee'),
                valeur: montantTexte(f.entier('solde'), f.texte('devise')),
                etiquettes: [EtiquetteEtat(f.texte('statut'))],
                onTap: () => ouvrirDossier(context, [DetailFrais(f)]),
              ),
            'recus' => LigneDonnee(
                icone: Icons.receipt_rounded,
                titre: f.texte('recu'),
                detail: '${jourDe(f.date('le'))} · ${f.texte('libelle')}',
                valeur: montantTexte(f.entier('montant'), f.texte('devise')),
                action: Builder(
                  builder: (b) => IconButton(
                      tooltip: t('Télécharger le PDF'),
                      onPressed: () => partagerPiece(
                          b, pieceRecuFrais(f, etab?.nom ?? ''),
                          logo: lireLogo(ref)),
                      icon: const Icon(Icons.picture_as_pdf_rounded)),
                ),
              ),
            _ => LigneDonnee(
                icone: Icons.feedback_rounded,
                titre: libelleObjet(f.texte('objet')),
                detail: [f.texte('reference'), jourDe(f.date('deposeeLe'))]
                    .where((x) => x.isNotEmpty)
                    .join(' · '),
                etiquettes: [EtiquetteEtat(f.texte('statut'))],
                onTap: () => ouvrirDossier(context, [DetailReclamation(f)]),
              ),
          },
        ),
      ),
    );
  }
}
