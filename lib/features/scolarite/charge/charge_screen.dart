import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/accueil_providers.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/seance.dart';
import '../../../models/user_model.dart';
import '../../../services/charge_enseignants.dart';

/// Heures de chaque enseignant et matières encore sans enseignant.
class ChargeScreen extends ConsumerWidget {
  const ChargeScreen({super.key});

  static String _promo(String id) => id.replaceAll('_', ' ');

  void _detail(BuildContext context, ChargeEnseignant c) => ouvrirPanneau<void>(
        context,
        (context) => ListView(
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
                  _promo(m.promoId),
                  for (final s in c.seances)
                    if (s.seance.matiereId == m.id)
                      '${nomJour(s.jour)} ${s.seance.heure} – ${s.seance.fin}',
                ].join(' · '),
              ),
              const SizedBox(height: 8),
            ],
            if (c.matieres.isEmpty) Text(t('Aucune matière affectée')),
          ],
        ),
      );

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
            t('Promotions'),
          ],
          lignes: () => [
            for (final c in charges.valueOrNull ?? const <ChargeEnseignant>[])
              [
                c.nom,
                (c.minutes / 60).toStringAsFixed(2),
                c.matieres.map((m) => m.nom).join(', '),
                c.promos.map(_promo).join(', '),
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
            Text(t('Heures de la semaine type, d\'après les plannings publiés. Un cours commun à deux promotions compte une fois.'),
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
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
            onTap: () => _detail(context, c),
          ),
        ),
      ),
    );
  }
}
