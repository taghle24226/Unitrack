import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/montants.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../services/auth_service.dart';
import '../../auth/providers/session_provider.dart';
import '../../charge/domain/charge_enseignants.dart' show dureeTexte;
import '../application/recrutement_providers.dart';
import '../domain/disciplines.dart';
import '../domain/reseau.dart';

/// Appelle le serveur et dit ce qui s'est passé. Renvoie `null` après un refus.
Future<Map<String, dynamic>?> agir(
    BuildContext context, WidgetRef ref, String action,
    [Map<String, Object?> donnees = const {}, String? succes]) async {
  try {
    final r = await appelerServeur(context, ref, action, donnees);
    if (succes != null && context.mounted) afficherMessage(context, succes);
    return r;
  } catch (e) {
    if (context.mounted) {
      afficherMessage(context, messageErreur(e), erreur: true);
    }
    return null;
  }
}

/// Bouton d'une action sur le serveur : inactif pendant l'envoi, si bien
/// qu'un double toucher n'envoie qu'une fois.
class BoutonAction extends StatefulWidget {
  final String label;
  final IconData? icone;
  final Future<void> Function() onPressed;
  final bool principal, danger;
  const BoutonAction(this.label, this.onPressed,
      {super.key, this.icone, this.principal = false, this.danger = false});

  @override
  State<BoutonAction> createState() => _BoutonActionState();
}

class _BoutonActionState extends State<BoutonAction> {
  bool _envoi = false;

  Future<void> _faire() async {
    if (_envoi) return;
    setState(() => _envoi = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enfant = Row(mainAxisSize: MainAxisSize.min, children: [
      if (_envoi)
        const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2))
      else if (widget.icone != null)
        Icon(widget.icone, size: 18),
      if (_envoi || widget.icone != null) const SizedBox(width: 8),
      Flexible(child: Text(widget.label)),
    ]);
    final onPressed = _envoi ? null : _faire;
    return widget.principal
        ? FilledButton(onPressed: onPressed, child: enfant)
        : OutlinedButton(
            onPressed: onPressed,
            style: widget.danger
                ? OutlinedButton.styleFrom(
                    foregroundColor: context.encre(AppColors.danger))
                : null,
            child: enfant);
  }
}

Color couleurStatut(String s) => switch (s) {
      'publiee' || 'pourvue' || 'confirmee' || 'confirme' => AppColors.success,
      'pause' || 'proposition' || 'entretien' => AppColors.amber,
      'refusee' || 'annulee' || 'annule' => AppColors.danger,
      'envoyee' || 'discussion' => AppColors.primary,
      _ => AppColors.textHint,
    };

/// Contenu d'un onglet lu en direct : chargement, vide, erreur et réessai.
class ListeOnglet extends ConsumerWidget {
  final ListeReseau liste;
  final String cle;
  final String Function(Fiche) texte;
  final Widget Function(BuildContext, Fiche) ligne;
  final Widget vide;
  final List<Filtre<Fiche>> filtres;
  final List<Widget> entete;
  final Iterable<Fiche> Function(List<Fiche>)? garder;
  const ListeOnglet({
    super.key,
    required this.liste,
    required this.cle,
    required this.texte,
    required this.ligne,
    required this.vide,
    this.filtres = const [],
    this.entete = const [],
    this.garder,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valeur = ref.watch(listeReseauProvider(liste));
    return VueAsync(
      valeur: valeur,
      reessayer: () => ref.invalidate(listeReseauProvider(liste)),
      contenu: (tranche) => ListeDonnees<Fiche>(
        cle: cle,
        sousBarre: false,
        elements: [
          ...(garder?.call(tranche.elements) ?? tranche.elements),
        ],
        texte: texte,
        ligne: ligne,
        filtres: filtres,
        entete: entete,
        vide: vide,
        suite: tranche.encore ? () => allonger(ref, liste) : null,
      ),
    );
  }
}

String nomsDisciplines(Fiche f) =>
    f.textes('disciplines').map(nomDiscipline).join(' · ');

/// « 250 MRU par heure », ou rien si l'établissement ne l'a pas dit.
String remuneration(Fiche o) => o.entier('remuneration') == 0
    ? ''
    : '${montantTexte(o.entier('remuneration'), 'MRU')} '
        '${libelleRemuneration(o.texte('uniteRemuneration'))}';

String jourOu(DateTime? d) => d == null ? '' : dateHeure(d);

/// Horaires d'une annonce, et le lieu dont l'heure est affichée.
List<(String, String)> lignesHoraires(Fiche o, {bool restants = false}) => [
      (t('Période'), textePeriode(o.texte('du'), o.texte('au'))),
      (
        t('Créneaux'),
        o.oui('flexible') && o.fiches('plages').isEmpty
            ? t('À définir ensemble')
            : [
                if (restants)
                  for (final s in o.fiches('libres')) texteSegment(s.donnees, o)
                else
                  for (final p in o.fiches('plages')) textePlage(p.donnees),
                if (o.oui('flexible')) t('Horaires adaptables'),
              ].join('\n')
      ),
      if (o.textes('exceptions').isNotEmpty)
        (
          t('Sauf'),
          [
            for (final d in o.textes('exceptions'))
              dateCourte(DateTime.parse(d)),
          ].join(', ')
        ),
      (t('Fuseau horaire'), heureDe(o.texte('fuseau'))),
    ];

/// Pourquoi une offre et un enseignant se correspondent, et ce qu'il reste à
/// voir ensemble. Aucune note, aucun classement.
class CarteCorrespondance extends StatelessWidget {
  final Fiche c;
  final String titre, fuseau;
  const CarteCorrespondance(this.c,
      {super.key, required this.titre, required this.fuseau});

  @override
  Widget build(BuildContext context) {
    final communs = c.fiches('creneaux');
    final reste = c.textes('aConfirmer');
    return CarteInfos(titre: titre, lignes: [
      (
        t('Discipline commune'),
        c.textes('disciplines').isEmpty
            ? t('Aucune pour le moment')
            : c.textes('disciplines').map(nomDiscipline).join(' · ')
      ),
      if (communs.isNotEmpty) ...[
        (t('Créneaux communs'), communs.map(texteMotif).join('\n')),
        (
          t('Durée commune'),
          t('{duree} par semaine',
              {'duree': dureeTexte(c.entier('minutesParSemaine'))})
        ),
        (t('Fuseau horaire'), heureDe(fuseau)),
      ],
      if (reste.isNotEmpty)
        (t('À voir ensemble'), reste.map(libelleAConfirmer).join(', ')),
    ]);
  }
}

/// Instant de fin d'un jour « 2026-10-05 », à l'heure d'un lieu.
String finDeJour(String jour, String fuseau) {
  final j = DateTime.parse(jour);
  return finDuJour(j, lieuDe(fuseau)).toUtc().toIso8601String();
}

/// Écran d'attente commun aux pages de détail.
class PageDetail extends StatelessWidget {
  final String titre, accueil;
  final List<Widget> actions;
  final AsyncValue<Fiche?> valeur;
  final VoidCallback reessayer;
  final List<Widget> Function(Fiche) contenu;
  final String absent;
  const PageDetail({
    super.key,
    required this.titre,
    required this.accueil,
    required this.valeur,
    required this.reessayer,
    required this.contenu,
    required this.absent,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) => PageListe(
        titre: titre,
        accueil: accueil,
        actions: actions,
        body: VueAsync(
          valeur: valeur,
          reessayer: reessayer,
          contenu: (f) => f == null
              ? EtatVide(icone: Icons.search_off_rounded, titre: absent)
              : ListView(
                  padding: margesPage(context, sousBarre: true),
                  children: [
                    for (final w in contenu(f)) ...[
                      w,
                      const SizedBox(height: 14),
                    ],
                  ],
                ),
        ),
      );
}

/// Droit de l'agent connecté dans l'établissement ouvert.
/// Comment l'échange a commencé, vu du côté qui le lit.
String libelleGenre(Fiche c, Cote cote) => c.oui('candidat')
    ? t('Candidature')
    : c.texte('origine') != 'etablissement'
        ? t('Question')
        : cote.recrute
            ? t('Contact à votre initiative')
            : t('Contact de l\'établissement');

bool peutIci(WidgetRef ref, String droit) =>
    ref.watch(currentUserProvider).valueOrNull?.peut(droit) ?? false;

/// Racine des pages de recrutement du côté ouvert.
String racineDe(Cote c) =>
    c.recrute ? AppRoutes.recrutement : AppRoutes.opportunites;
String routeMission(Cote c, String id) => '${racineDe(c)}/missions/$id';

/// Nom de l'autre partie d'un fil ou d'une mission.
String autrePartie(Fiche f, Cote c) =>
    f.texte(c.recrute ? 'enseignant' : 'etablissement');
