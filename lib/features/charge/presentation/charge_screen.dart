import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/fiche.dart';
import '../../../models/seance.dart';
import '../../../models/user_model.dart';
import '../../auth/providers/session_provider.dart';
import '../application/charge_providers.dart';
import '../domain/bilan_heures.dart';
import '../domain/charge_enseignants.dart';
import 'heures_widgets.dart';

/// Heures de chaque enseignant et matières encore sans enseignant.
class ChargeScreen extends ConsumerWidget {
  const ChargeScreen({super.key});

  static String _promo(String id) => id.replaceAll('_', ' ');

  void _detail(BuildContext context, ChargeEnseignant c) =>
      ouvrirPanneau<void>(context, (context) => _DetailCharge(charge: c));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matieres = ref.watch(toutesLesMatieresProvider);
    final edts = ref.watch(tousLesEdtProvider);
    final personnel = ref.watch(personnelProvider);
    final charges = combiner(
      [matieres, edts, personnel],
      () => chargesEnseignants(
        {
          for (final e in edts.requireValue)
            e.id: SemaineType.depuisCreneaux(e.creneaux),
        },
        matieres.requireValue,
        {
          for (final p in personnel.requireValue)
            if (p.role == UserRole.enseignant) p.uid: p.nomComplet,
        },
      ),
    );
    final bilans = ref.watch(bilansProvider);
    final libres = [
      for (final m in matieres.valueOrNull ?? const [])
        if (m.enseignantId.isEmpty) m,
    ];
    return PageListe(
      titre: t('Charge des enseignants'),
      accueil: AppRoutes.dashboardScolarite,
      actions: [
        BoutonExport(
          nom: 'charge-enseignants',
          colonnes: [
            t('Enseignant'), t('Heures par semaine'), t('Matières'), //
            t('Promotions'), t('Mois'), t('Planifiées'), t('Assurées'), //
            t('Annulées'), t('Passées, non déclarées'), //
            t('Vacations assurées'), t('Surveillances d\'examen'), //
            t('Contrat'),
          ],
          lignes: () => [
            for (final c in charges.valueOrNull ?? const <ChargeEnseignant>[])
              [
                c.nom,
                (c.minutes / 60).toStringAsFixed(2),
                c.matieres.map((m) => m.nom).join(', '),
                c.promos.map(_promo).join(', '),
                moisAnnee(ref.read(moisHeuresProvider)),
                if (bilans.valueOrNull?[c.id] case final b?) ...[
                  for (final m in [
                    b.planifiees, b.assurees, b.annulees, b.nonDeclarees, //
                    b.vacations, b.surveillances,
                  ])
                    (m / 60).toStringAsFixed(2),
                  contratTexte(b),
                ],
              ],
          ],
        ),
      ],
      body: VueAsync(
        valeur: charges,
        reessayer: () {
          ref.invalidate(toutesLesMatieresProvider);
          ref.invalidate(tousLesEdtProvider);
          ref.invalidate(personnelProvider);
        },
        contenu: (l) => ListeDonnees<ChargeEnseignant>(
          cle: 'charge',
          elements: l,
          entete: [
            Text(t('Heures de la semaine type, d\'après les plannings publiés. Un cours commun à deux promotions compte une fois. Une faible charge ne veut pas dire que la personne est disponible.'),
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
            const SizedBox(height: 8),
            const SelecteurMois(),
            const SizedBox(height: 12),
            if (libres.isNotEmpty) ...[
              BandeauInfo(
                t('Sans enseignant : {matieres}', {
                  'matieres': [
                    for (final m in libres) '${m.nom} (${_promo(m.promoId)})',
                  ].join(', '),
                }),
                icone: Icons.person_search_rounded,
                couleur: AppColors.amber,
              ),
              const SizedBox(height: 12),
            ],
          ],
          texte: (c) => '${c.nom} ${c.matieres.map((m) => m.nom).join(' ')}',
          vide: EtatVide(
              icone: Icons.co_present_rounded,
              titre: t('Aucun enseignant dans l\'équipe')),
          ligne: (context, c) => LigneDonnee(
            icone: Icons.co_present_rounded,
            titre: c.nom,
            detail: [
              tn(c.matieres.length, '{n} matière', '{n} matières'),
              if (c.seances.isNotEmpty) ...[
                tn(c.seances.length, '{n} séance', '{n} séances'),
                tn(c.jours, '{n} jour', '{n} jours'),
              ],
            ].join(' · '),
            valeur: dureeTexte(c.minutes),
            etiquettes: [
              if (bilans.valueOrNull?[c.id] case final b?) ...[
                if (b.aValider > 0)
                  Etiquette(tn(b.aValider, '{n} à valider', '{n} à valider'),
                      couleur: AppColors.amber),
                if (b.contrat == null)
                  Etiquette(t('Obligation inconnue'),
                      couleur: AppColors.textHint),
              ],
            ],
            onTap: () => _detail(context, c),
          ),
        ),
      ),
    );
  }
}

/// Matières, heures du mois et déclarations d'un enseignant.
class _DetailCharge extends ConsumerWidget {
  final ChargeEnseignant charge;
  const _DetailCharge({required this.charge});

  Future<void> _contrat(BuildContext context, BilanHeures b) => ouvrirFormulaire(
      context,
      titre: t('Obligation de service'),
      message: t(
          'Recopiez ce que prévoit le contrat. UniTrack ne calcule ni salaire ni heures dues.'),
      champs: (_) => [
            ChampChoix('statut', t('Statut'),
                initiale: b.statut.isEmpty ? 'inconnu' : b.statut,
                options: [
                  ('inconnu', t('Non renseigné')),
                  ('permanent', t('Permanent')),
                  ('vacataire', t('Vacataire')),
                ]),
            ChampNombre('heures', t('Heures prévues'),
                requis: false, initiale: b.contrat, min: 1, max: 3000),
            ChampChoix('periode', t('Période'),
                initiale: b.periodeContrat,
                options: [
                  ('semaine', t('Par semaine')),
                  ('semestre', t('Par semestre')),
                  ('annee', t('Par an')),
                ]),
          ],
      bouton: t('Enregistrer'),
      action: 'charge.contrat',
      donnees: (v) => {
            'uid': charge.id,
            'statut': v['statut'],
            'heures': v['heures'],
            'periode': v['periode'],
          },
      succes: t('Obligation enregistrée'));

  Future<void> _valider(BuildContext context, Fiche h) => ouvrirFormulaire(
      context,
      titre: h.texte('matiere'),
      message:
          '${dateCourte(DateTime.parse(h.texte('date')))} · ${h.texte('statut') == 'annulee' ? t('Annulée') : t('Assurée')}'
          '${h.texte('motif').isEmpty ? '' : ' · ${h.texte('motif')}'}',
      champs: (v) => [
            ChampChoix('statut', t('Déclaration'),
                initiale: h.texte('statut'),
                options: [
                  ('assuree', t('Assurée')),
                  ('annulee', t('Annulée')),
                ]),
            ChampNombre('minutes', t('Minutes'),
                initiale: h.entier('minutes'), max: 1440),
            if ((v['minutes'] ?? h.entier('minutes')) != h.entier('minutes') ||
                (v['statut'] ?? h.texte('statut')) != h.texte('statut'))
              ChampTexte('motif', t('Motif de la correction'), max: 300),
          ],
      bouton: t('Valider'),
      action: 'heures.valider',
      donnees: (v) => {
            'id': h.id,
            'statut': v['statut'],
            'minutes': v['minutes'],
            'motif': v['motif'] ?? '',
          },
      succes: t('Heures validées'));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = charge;
    final bilan = ref.watch(bilansProvider.select((b) => b.valueOrNull?[c.id]));
    final gere = ref.watch(currentUserProvider
        .select((u) => u.valueOrNull?.peut('structure.gerer') ?? false));
    final heures = [
      for (final h
          in ref.watch(heuresMoisProvider('')).valueOrNull ?? const <Fiche>[])
        if (h.texte('uid') == c.id) h,
    ];
    return ListView(
      shrinkWrap: true,
      padding: margesPage(context, haut: 0),
      children: [
        TitreSection(c.nom),
        const SizedBox(height: 12),
        for (final m in c.matieres) ...[
          LigneDonnee(
            icone: Icons.book_rounded,
            titre: m.nom,
            detail: [
              ChargeScreen._promo(m.promoId),
              for (final s in c.seances)
                if (s.seance.matiereId == m.id)
                  '${nomJour(s.jour)} ${s.seance.heure} – ${s.seance.fin}',
            ].join(' · '),
          ),
          const SizedBox(height: 8),
        ],
        if (c.matieres.isEmpty) Text(t('Aucune matière affectée')),
        const SizedBox(height: 10),
        const SelecteurMois(),
        if (bilan != null)
          CarteInfos(lignes: lignesBilan(bilan), actions: [
            if (gere)
              TextButton(
                  onPressed: () => _contrat(context, bilan),
                  child: Text(t('Modifier le contrat'))),
          ])
        else
          const Center(child: CircularProgressIndicator()),
        if (heures.isNotEmpty) ...[
          const SizedBox(height: 14),
          TitreSection(t('Déclarations du mois')),
          const SizedBox(height: 8),
        ],
        for (final h in heures) ...[
          LigneDonnee(
            icone: h.texte('statut') == 'annulee'
                ? Icons.event_busy_rounded
                : Icons.event_available_rounded,
            titre: h.texte('matiere'),
            detail: [
              dateCourte(DateTime.parse(h.texte('date'))),
              h.texte('statut') == 'annulee' ? t('Annulée') : t('Assurée'),
              if (h.fiches('corrections').isNotEmpty) t('Corrigée'),
            ].join(' · '),
            valeur: dureeTexte(h.entier('minutes')),
            etiquettes: [
              h.oui('valide')
                  ? Etiquette(t('Validée'), couleur: AppColors.indigo)
                  : Etiquette(t('À valider'), couleur: AppColors.amber),
            ],
            onTap: gere ? () => _valider(context, h) : null,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
