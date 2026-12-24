import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/absence_model.dart';
import '../../../models/matiere_model.dart';
import '../../../models/promo.dart';
import '../../../models/seance.dart';
import '../../../models/user_model.dart';
import '../cours/creer_cours_screen.dart' show AucuneMatiere;

class SaisirAbsencesScreen extends ConsumerStatefulWidget {
  final String? matiereId;
  const SaisirAbsencesScreen({super.key, this.matiereId});

  @override
  ConsumerState<SaisirAbsencesScreen> createState() =>
      _SaisirAbsencesScreenState();
}

class _SaisirAbsencesScreenState extends ConsumerState<SaisirAbsencesScreen>
    with SoumissionMixin {
  late String? _matiereId = widget.matiereId;
  DateTime? _seance;

  /// Appel en cours de saisie : étudiant absent → absence justifiée.
  /// `null` tant que rien n'a été modifié : l'écran suit alors la base.
  Map<String, bool>? _appel;
  int _annulations = 0;

  Future<void> _changer(void Function() changement) async {
    if (_appel != null &&
        !await confirmer(
          context,
          titre: t('Abandonner cet appel ?'),
          message: t('Il n\'a pas encore été enregistré.'),
          action: t('Abandonner'),
          danger: true,
        )) {
      // Les listes déroulantes reviennent à la séance affichée.
      if (mounted) setState(() => _annulations++);
      return;
    }
    if (!mounted) return;
    setState(() {
      _appel = null;
      changement();
    });
  }

  Future<void> _enregistrer(DateTime date, Set<String> dejaSaisis) async {
    final ok = await soumettre(
      () => ref.read(repositoryProvider).enregistrerAbsences(
            matiereId: _matiereId!,
            date: date,
            absents: _appel!,
            dejaSaisis: dejaSaisis,
          ),
      succes: t('Appel enregistré'),
    );
    if (ok && mounted) setState(() => _appel = null);
  }

  @override
  Widget build(BuildContext context) {
    final matieres = ref.watch(matieresEnseignantProvider);
    final edts = ref.watch(tousLesEdtProvider);
    return GardeSaisie(
      modifie: _appel != null,
      child: Scaffold(
        appBar: barreApp(t('Saisir les absences'),
            accueil: AppRoutes.dashboardEnseignant),
        body: VueAsync(
          valeur: combiner([matieres, edts],
              () => (matieres.requireValue, edts.requireValue)),
          reessayer: () {
            ref.invalidate(matieresEnseignantProvider);
            ref.invalidate(tousLesEdtProvider);
          },
          contenu: (donnees) {
            final (liste, emplois) = donnees;
            if (liste.isEmpty) return const AucuneMatiere();
            final matiere =
                liste.where((m) => m.id == _matiereId).firstOrNull ??
                    liste.first;
            _matiereId = matiere.id;
            final seances = SeanceDatee.passees(
              SemaineType.pourMatieres(emplois, {matiere.id}),
              matiere.id,
              ref.watch(horlogeProvider)(),
              calendrier: ref.watch(calendrierProvider),
            );
            return _page(liste, matiere, seances);
          },
        ),
      ),
    );
  }

  Widget _page(List<MatiereModel> liste, MatiereModel matiere,
      List<SeanceDatee> seances) {
    final choisie = seances.where((s) => s.date == _seance).firstOrNull ??
        seances.firstOrNull;
    return Column(
      children: [
        Padding(
          padding: margesPage(context).copyWith(bottom: 4),
          child: Column(
            children: [
              SelecteurMatiere(
                key: ValueKey((matiere.id, _annulations)),
                matieres: liste,
                valeur: matiere.id,
                onChange: envoi
                    ? null
                    : (v) => _changer(() {
                          _matiereId = v;
                          _seance = null;
                        }),
              ),
              if (choisie != null) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<DateTime>(
                  key: ValueKey((matiere.id, choisie.date, _annulations)),
                  initialValue: choisie.date,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: t('Séance'),
                    prefixIcon: const Icon(Icons.event_rounded),
                  ),
                  items: [
                    for (final s in seances)
                      DropdownMenuItem(
                        value: s.date,
                        child: Text(
                            '${s.seance.type} · ${seanceDatee(s.date)} · ${s.seance.salle}',
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: envoi ? null : (d) => _changer(() => _seance = d),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: choisie == null
              ? EtatVide(
                  icone: Icons.event_busy_rounded,
                  titre: t('Aucune séance à pointer'),
                  message: t(
                      'Les TD et TP des quatre dernières semaines apparaissent ici, une fois l\'emploi du temps publié.'),
                )
              : _appelDe(matiere, choisie),
        ),
      ],
    );
  }

  Widget _appelDe(MatiereModel matiere, SeanceDatee seance) {
    final promo = Promo.depuisId(matiere.promoId);
    final etudiants = promo == null
        ? const AsyncData(<UserModel>[])
        : ref.watch(etudiantsPromoProvider(promo));
    final absences = ref.watch(absencesMatiereProvider(matiere.id));
    return VueAsync(
      valeur: combiner([etudiants, absences],
          () => (etudiants.requireValue, absences.requireValue)),
      reessayer: () {
        if (promo != null) ref.invalidate(etudiantsPromoProvider(promo));
        ref.invalidate(absencesMatiereProvider(matiere.id));
      },
      contenu: (donnees) {
        final (inscrits, toutes) = donnees;
        if (inscrits.isEmpty) {
          return EtatVide(
              icone: Icons.groups_rounded, titre: t('Aucun étudiant inscrit'));
        }
        final enBase = {
          for (final AbsenceModel a in toutes)
            if (a.date == seance.date) a.etudiantId: a.justifiee,
        };
        final appel = _appel ?? enBase;
        void modifier(void Function(Map<String, bool>) f) =>
            setState(() => f(_appel ??= Map.of(enBase)));
        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: margesPage(context).copyWith(bottom: 8),
                itemCount: inscrits.length,
                itemBuilder: (_, i) => _LigneAppel(
                  etudiant: inscrits[i],
                  absent: appel.containsKey(inscrits[i].uid),
                  justifiee: appel[inscrits[i].uid] ?? false,
                  onAbsent: envoi
                      ? null
                      : (v) => modifier((a) => v
                          ? a[inscrits[i].uid] = false
                          : a.remove(inscrits[i].uid)),
                  onJustifiee: envoi
                      ? null
                      : (v) => modifier((a) => a[inscrits[i].uid] = v),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: GradientButton(
                  label: tn(appel.length, 'Enregistrer · {n} absent',
                      'Enregistrer · {n} absents'),
                  icone: Icons.save_rounded,
                  gradient: AppColors.accentGradient,
                  chargement: envoi,
                  onPressed: _appel == null
                      ? null
                      : () => _enregistrer(seance.date, enBase.keys.toSet()),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LigneAppel extends StatelessWidget {
  final UserModel etudiant;
  final bool absent, justifiee;
  final ValueChanged<bool>? onAbsent, onJustifiee;

  const _LigneAppel({
    required this.etudiant,
    required this.absent,
    required this.justifiee,
    required this.onAbsent,
    required this.onJustifiee,
  });

  @override
  Widget build(BuildContext context) => Carte(
        margin: const EdgeInsets.only(bottom: 8),
        padding: EdgeInsets.zero,
        bordure: absent ? AppColors.danger.withAlpha(110) : null,
        child: Column(
          children: [
            SwitchListTile(
              value: absent,
              onChanged: onAbsent,
              activeThumbColor: AppColors.danger,
              secondary: Avatar(etudiant.nomComplet,
                  couleur: absent ? AppColors.danger : context.accentFond),
              title: Text(etudiant.nomComplet,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(absent ? t('Absent') : t('Présent'),
                  style: TextStyle(
                      fontSize: 12,
                      color: absent
                          ? context.encre(AppColors.danger)
                          : context.textSecondaryColor)),
            ),
            if (absent)
              CheckboxListTile(
                value: justifiee,
                onChanged: onJustifiee == null ? null : (v) => onJustifiee!(v!),
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(t('Absence justifiée')),
              ),
          ],
        ),
      );
}
