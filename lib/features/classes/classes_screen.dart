import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/accueil_providers.dart';
import '../../core/listes/liste_serveur.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/router.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../models/matiere_model.dart';
import '../../models/user_model.dart';
import '../auth/providers/session_provider.dart';

/// Adresse des classes dans l'espace ouvert.
String routeClasses(UserRole role) => switch (role) {
      UserRole.etudiant => AppRoutes.classesEtudiant,
      UserRole.enseignant => AppRoutes.classesEnseignant,
      UserRole.scolarite => AppRoutes.classesScolarite,
    };

/// Noms de groupes saisis dans un seul champ.
List<String> lireGroupes(Object? v) => {
      for (final g in '${v ?? ''}'.split(RegExp(r'[,;\n]')))
        if (g.trim().isNotEmpty) g.trim(),
    }.toList();

/// Classes de l'espace ouvert : celles qu'on suit, qu'on enseigne ou qu'on
/// gère. [code] vient d'un lien ou d'un QR d'invitation.
class ClassesScreen extends ConsumerStatefulWidget {
  final String code, etablissement;
  const ClassesScreen({super.key, this.code = '', this.etablissement = ''});

  @override
  ConsumerState<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends ConsumerState<ClassesScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.code.isEmpty || !_bonEtablissement) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rejoindre();
    });
  }

  /// Un code n'existe que dans l'établissement qui l'a créé.
  bool get _bonEtablissement =>
      widget.etablissement.isEmpty ||
      widget.etablissement == ref.read(institutionIdProvider);

  Future<void> _rejoindre() async {
    final r = await ouvrirFormulaire(
      context,
      titre: t('Rejoindre une classe'),
      message: t('Entrez le code donné par votre enseignant.'),
      champs: (_) => [
        ChampTexte('code', t('Code de la classe'),
            initiale: widget.code, max: 20, code: true),
      ],
      bouton: t('Rejoindre'),
      action: 'classe.rejoindre',
      donnees: (v) => v,
    );
    if (r == null || !mounted) return;
    if (r['statut'] == 'actif') {
      context.ouvrir('${AppRoutes.classesEtudiant}/${r['classeId']}');
    } else {
      afficherMessage(context,
          t('Demande envoyée. La classe s\'ouvrira quand l\'enseignant l\'aura acceptée.'));
    }
  }

  Future<void> _creer(UserModel user) async {
    final gere = user.role == UserRole.scolarite;
    final matieres = ref
            .read(gere ? toutesLesMatieresProvider : matieresEnseignantProvider)
            .valueOrNull ??
        const <MatiereModel>[];
    if (matieres.isEmpty) {
      afficherMessage(
          context,
          gere
              ? t('Créez d\'abord une matière.')
              : t('Aucune matière ne vous est encore attribuée.'),
          erreur: true);
      return;
    }
    final equipe = gere
        ? [
            for (final p in ref.read(personnelProvider).valueOrNull ??
                const <UserModel>[])
              if (p.roles.contains('enseignant') && p.statut == 'actif')
                (p.uid, p.nomComplet),
          ]
        : const <(String, String)>[];
    final r = await ouvrirFormulaire(
      context,
      titre: t('Créer une classe'),
      champs: (_) => [
        ChampTexte('nom', t('Nom de la classe'), max: 120),
        ChampChoix('matiereId', t('Matière'), options: [
          for (final m in matieres)
            (m.id, '${m.nom} · ${m.promoId.replaceAll('_', ' ')}'),
        ]),
        if (equipe.isNotEmpty)
          ChampPlusieurs('enseignants', t('Coenseignants'),
              requis: false,
              aide: t('L\'enseignant de la matière est ajouté d\'office.'),
              options: equipe),
        ChampTexte('groupes', t('Groupes'),
            requis: false, aide: t('Séparés par des virgules : TD1, TD2.')),
        ChampOui('reservePromo', t('Réserver à la promotion de la matière'),
            initiale: true),
        ChampOui('approbation', t('Valider chaque demande')),
      ],
      bouton: t('Créer'),
      action: 'classe.creer',
      donnees: (v) => {
        'nom': v['nom'],
        'matiereId': v['matiereId'],
        'enseignants': [...?(v['enseignants'] as Set<String>?)],
        'groupes': lireGroupes(v['groupes']),
        'reservePromo': v['reservePromo'],
        'approbation': v['approbation'],
      },
      succes: t('Classe créée'),
    );
    if (r != null && mounted) {
      context.ouvrir('${routeClasses(user.role)}/${r['classeId']}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    if (user == null) return const SizedBox.shrink();
    final etudiant = user.role == UserRole.etudiant;
    if (!etudiant) {
      // Chargées d'avance pour le formulaire de création.
      ref.watch(user.role == UserRole.scolarite
          ? toutesLesMatieresProvider
          : matieresEnseignantProvider);
      if (user.role == UserRole.scolarite) ref.watch(personnelProvider);
    }
    final gere = user.role == UserRole.scolarite;
    final entete = <Widget>[
      if (!_bonEtablissement) ...[
        BandeauInfo(
            t('Cette invitation vient d\'un autre établissement. Ouvrez-le depuis « Mes établissements », puis suivez de nouveau le lien.'),
            couleur: AppColors.warning),
        const SizedBox(height: 12),
      ],
    ];
    final vide = EtatVide(
      icone: Icons.groups_rounded,
      titre: t('Aucune classe'),
      message: etudiant
          ? t('Entrez le code donné par votre enseignant pour rejoindre sa classe.')
          : t('Créez une classe, puis invitez les étudiants avec un code, un lien ou un QR.'),
    );
    Widget ligne(BuildContext context, Fiche c) => LigneDonnee(
          icone: Icons.groups_rounded,
          titre: c.texte('nom'),
          detail: [
            c.texte('matiere'),
            if (etudiant) c.textes('enseignantsNoms').join(', '),
            if (!etudiant) c.texte('promoId').replaceAll('_', ' '),
            if (!etudiant)
              tn(c.entier('participants'), '{n} étudiant', '{n} étudiants'),
          ].where((x) => x.isNotEmpty).join(' · '),
          etiquettes: [
            if (c.oui('archivee'))
              Etiquette(t('Archivée'), couleur: AppColors.textHint),
          ],
          onTap: () => context.ouvrir('${routeClasses(user.role)}/${c.id}'),
        );
    return PageListe(
      titre: etudiant || user.role == UserRole.enseignant
          ? t('Mes classes')
          : t('Classes'),
      accueil: accueilDe(user.role),
      boutonFlottant: FloatingActionButton.extended(
        onPressed: etudiant ? _rejoindre : () => _creer(user),
        icon: Icon(etudiant ? Icons.login_rounded : Icons.add_rounded),
        label: Text(etudiant ? t('Rejoindre') : t('Créer une classe')),
      ),
      body: gere
          ? ListeServeur(
              source: SourceListe('classes', RequeteListe('classes'), [
                FiltreServeur('archivee', t('État'),
                    [('ouverte', t('En cours')), ('archivee', t('Archivées'))],
                    valeur: (v) => v == 'archivee'),
              ]),
              entete: entete,
              vide: vide,
              ligne: ligne,
            )
          : VueAsync(
              valeur: ref.watch(classesProvider),
              reessayer: () => ref.invalidate(classesProvider),
              contenu: (l) => ListeDonnees<Fiche>(
                cle: 'classes',
                elements: l,
                entete: entete,
                texte: (c) =>
                    '${c.texte('nom')} ${c.texte('matiere')} ${c.textes('enseignantsNoms').join(' ')}',
                filtres: [
                  Filtre(
                      'etat',
                      t('État'),
                      [
                        ('ouverte', t('En cours')),
                        ('archivee', t('Archivées'))
                      ],
                      (c, v) => c.oui('archivee') == (v == 'archivee')),
                ],
                vide: vide,
                ligne: ligne,
              ),
            ),
    );
  }
}
