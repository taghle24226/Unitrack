import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../core/widgets/verre.dart';
import '../../../models/cours_model.dart';
import '../../../models/matiere_model.dart';

class MatiereDetailScreen extends ConsumerWidget {
  final String id;
  const MatiereDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matieres = ref.watch(mesMatieresProvider);
    final matiere = matieres.valueOrNull?.where((m) => m.id == id).firstOrNull;
    if (matiere == null) {
      return Scaffold(
        appBar: barreApp(t('Matière'), accueil: AppRoutes.matieres),
        body: VueAsync(
          valeur: matieres,
          reessayer: () => ref.invalidate(mesMatieresProvider),
          contenu: (_) => EtatVide(
            icone: Icons.search_off_rounded,
            titre: t('Matière introuvable'),
            message: t('Elle ne fait plus partie de votre promotion.'),
          ),
        ),
      );
    }

    final couleur = couleurPour(matiere.id);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: Column(
          children: [
            _Entete(matiere: matiere, couleur: couleur),
            Material(
              color: context.surfaceColor,
              child: TabBar(
                indicatorColor: couleur,
                labelColor: context.encre(couleur),
                unselectedLabelColor: context.textSecondaryColor,
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                tabs: [
                  Tab(text: t('Cours')),
                  Tab(text: t('Notes')),
                  Tab(text: t('Infos')),
                ],
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: TabBarView(
                  children: [
                    _OngletCours(matiere.id),
                    _OngletNotes(matiere, couleur),
                    _OngletInfos(matiere, couleur),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Entete extends StatelessWidget {
  final MatiereModel matiere;
  final Color couleur;
  const _Entete({required this.matiere, required this.couleur});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(gradient: degrade(couleur)),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppBackButton(
                      accueil: AppRoutes.matieres, color: Colors.white),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            t('{credits} ECTS · Coeff. {coefficient}', {
                              'credits': matiere.credits,
                              'coefficient': matiere.coefficient,
                            }),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Text(matiere.nom,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 22)),
                        if (matiere.enseignantNom.isNotEmpty)
                          Text(matiere.enseignantNom,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _OngletCours extends ConsumerWidget {
  final String matiereId;
  const _OngletCours(this.matiereId);

  @override
  Widget build(BuildContext context, WidgetRef ref) => VueAsync(
        valeur: ref.watch(coursPubliesProvider(matiereId)),
        reessayer: () => ref.invalidate(coursPubliesProvider(matiereId)),
        contenu: (cours) => cours.isEmpty
            ? EtatVide(
                icone: Icons.menu_book_rounded,
                titre: t('Aucun cours publié'),
                message: t('Les cours apparaîtront ici dès leur publication.'),
              )
            : ListView(
                padding: margesPage(context, haut: 16),
                children: [for (final c in cours) _CarteCours(c)],
              ),
      );
}

class _CarteCours extends StatelessWidget {
  final CoursModel cours;
  const _CarteCours(this.cours);

  @override
  Widget build(BuildContext context) => Carte(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        onTap: () => ouvrirPanneau<void>(context, (_) => DetailCours(cours)),
        child: Row(
          children: [
            const Icon(Icons.menu_book_rounded, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cours.titre,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: context.textPrimaryColor)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      jourInstant(cours.createdAt),
                      if (cours.fichiers.isNotEmpty)
                        tn(cours.fichiers.length, '{n} fichier',
                            '{n} fichiers'),
                    ].join(' · '),
                    style: TextStyle(
                        fontSize: 12, color: context.textSecondaryColor),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: context.textHintColor),
          ],
        ),
      );
}

/// Contenu complet d'un cours, partagé avec l'espace enseignant.
class DetailCours extends StatelessWidget {
  final CoursModel cours;
  const DetailCours(this.cours, {super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 4, 20, 20 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cours.titre,
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor)),
            const SizedBox(height: 4),
            Text(jourInstant(cours.createdAt),
                style:
                    TextStyle(fontSize: 12, color: context.textSecondaryColor)),
            const SizedBox(height: 16),
            SelectableText(cours.contenu,
                textDirection: TexteLibre.sens(cours.contenu),
                style: TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: context.textPrimaryColor)),
            for (final f in cours.fichiers) ...[
              const SizedBox(height: 12),
              LienFichier(f),
            ],
            for (final l in cours.liens) ...[
              const SizedBox(height: 12),
              LienFichier(l, nom: l),
            ],
          ],
        ),
      );
}

class _OngletNotes extends ConsumerWidget {
  final MatiereModel matiere;
  final Color couleur;
  const _OngletNotes(this.matiere, this.couleur);

  @override
  Widget build(BuildContext context, WidgetRef ref) => VueAsync(
        valeur: ref.watch(releveProvider(matiere.semestre)),
        reessayer: () => ref.invalidate(mesNotesProvider),
        contenu: (releve) {
          final ligne = releve.lignes
              .where((l) => l.matiere.id == matiere.id)
              .firstOrNull;
          final moyenne = ligne?.moyenne;
          if (moyenne == null) {
            return EtatVide(
              icone: Icons.grade_rounded,
              titre: t('Pas encore de note'),
              message: t('Vos notes apparaîtront ici dès leur saisie.'),
            );
          }
          final config = releve.config;
          return ListView(
            padding: margesPage(context, haut: 16),
            children: [
              BandeauPage(
                gradient: degrade(couleur),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('Moyenne provisoire'),
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13)),
                    Text('${moyenne.toStringAsFixed(2)}/20',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 30,
                            letterSpacing: -1)),
                    Text(
                        ref
                                .watch(calculProvider)
                                .estMatiereValidee(moyenne, config)
                            ? t('Seuil de la matière atteint ({seuilMatiere})',
                                {'seuilMatiere': nombre(config.seuilMatiere)})
                            : t('Sous le seuil de la matière ({seuilMatiere})',
                                {'seuilMatiere': nombre(config.seuilMatiere)}),
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (final (type, note) in [
                ('TD', ligne!.note?.td),
                if (matiere.aTP) ('TP', ligne.note?.tp),
                (t('Examen'), ligne.note?.examen),
              ])
                Carte(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(type,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: context.textPrimaryColor)),
                      ),
                      PastilleNote(note),
                    ],
                  ),
                ),
            ],
          );
        },
      );
}

class _OngletInfos extends ConsumerWidget {
  final MatiereModel matiere;
  final Color couleur;
  const _OngletInfos(this.matiere, this.couleur);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(configCalculProvider).valueOrNull;
    final promo = ref.watch(promoProvider);
    String pct(double v) => '${(v * 100).round()} %';
    return ListView(
      padding: margesPage(context, haut: 16),
      children: [
        Carte(
          child: Column(
            children: [
              _Ligne(
                  Icons.person_rounded,
                  t('Enseignant'),
                  matiere.enseignantNom.isEmpty ? '—' : matiere.enseignantNom,
                  couleur),
              _Ligne(
                  Icons.workspace_premium_rounded,
                  t('Crédits ECTS'),
                  t('{credits} crédits', {'credits': matiere.credits}),
                  couleur),
              _Ligne(Icons.calculate_rounded, t('Coefficient'),
                  '${matiere.coefficient}', couleur),
              if (matiere.semestre.isNotEmpty)
                _Ligne(Icons.date_range_rounded, t('Semestre'),
                    matiere.semestre, couleur),
              _Ligne(Icons.school_rounded, t('Promotion'), promo?.label ?? '—',
                  couleur),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (config != null)
          Carte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TitreSection(t('Évaluation')),
                const SizedBox(height: 8),
                for (final (label, poids) in matiere.aTP
                    ? [
                        ('TD', config.poidsTD),
                        ('TP', config.poidsTP),
                        (t('Examen'), config.poidsExam),
                      ]
                    : [
                        ('TD', config.poidsTDsansTP),
                        (t('Examen'), config.poidsExamSansTP),
                      ])
                  _Ligne(Icons.pie_chart_rounded, label, pct(poids), couleur),
              ],
            ),
          ),
      ],
    );
  }
}

class _Ligne extends StatelessWidget {
  final IconData icone;
  final String label, valeur;
  final Color couleur;
  const _Ligne(this.icone, this.label, this.valeur, this.couleur);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icone, color: couleur, size: 18),
            const SizedBox(width: 12),
            Text(label,
                style:
                    TextStyle(fontSize: 13, color: context.textSecondaryColor)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(valeur,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor)),
            ),
          ],
        ),
      );
}
