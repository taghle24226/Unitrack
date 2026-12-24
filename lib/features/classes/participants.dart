import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/note_widgets.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../models/promo.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../scolarite/dossiers/dossiers.dart';
import 'classe_screen.dart';

/// Enseignants et étudiants de la classe. Un étudiant ne voit que ses
/// enseignants et son propre groupe, jamais la liste des autres.
class ParticipantsClasse extends ConsumerWidget {
  final ContexteClasse c;
  const ParticipantsClasse(this.c, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!c.gere) return _moi(context, ref);
    // Suivies ici pour que les formulaires d'ajout s'ouvrent aussitôt.
    final promo = Promo.depuisId(c.classe.texte('promoId'));
    final promotion = promo == null
        ? const <UserModel>[]
        : ref.watch(etudiantsPromoProvider(promo)).valueOrNull ??
            const <UserModel>[];
    final equipe = [
      for (final p
          in ref.watch(personnelProvider).valueOrNull ?? const <UserModel>[])
        if (p.roles.contains('enseignant') && p.statut == 'actif') p,
    ];
    return VueAsync(
      valeur: ref.watch(participantsProvider(c.id)),
      reessayer: () => ref.invalidate(participantsProvider(c.id)),
      contenu: (l) => ListeDonnees<Fiche>(
        cle: 'participants',
        sousBarre: false,
        elements: [
          for (final s in ['demande', 'actif', 'exclu'])
            ...l.where((p) => p.texte('statut') == s),
        ],
        entete: [
          _enseignants(context, ref, equipe),
          const SizedBox(height: 16),
          TitreSection(t('Étudiants'),
              action: c.archivee
                  ? null
                  : TextButton(
                      onPressed: () => _ajouter(context, promotion, l),
                      child: Text(t('Ajouter')))),
          const SizedBox(height: 8),
        ],
        texte: (p) =>
            '${p.texte('nom')} ${p.texte('matricule')} ${p.texte('groupe')}',
        filtres: [
          Filtre(
              'statut',
              t('État'),
              [
                ('demande', t('Demandes')),
                ('actif', t('Dans la classe')),
                ('exclu', t('Retirés')),
              ],
              (p, v) => p.texte('statut') == v),
          if (c.classe.textes('groupes').isNotEmpty)
            Filtre(
                'groupe',
                t('Groupe'),
                [for (final g in c.classe.textes('groupes')) (g, g)],
                (p, v) => p.texte('groupe') == v),
        ],
        vide: EtatVide(
            icone: Icons.person_add_rounded,
            titre: t('Aucun étudiant'),
            message: t(
                'Partagez le code de la classe, ou ajoutez-les depuis la promotion.')),
        ligne: (context, p) => _ligne(context, ref, p),
      ),
    );
  }

  Widget _enseignants(
      BuildContext context, WidgetRef ref, List<UserModel> equipe) {
    final uids = c.classe.textes('enseignants');
    final noms = c.classe.textes('enseignantsNoms');
    return Carte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TitreSection(t('Enseignants'),
              action: c.archivee
                  ? null
                  : TextButton(
                      onPressed: () => ouvrirFormulaire(
                            context,
                            titre: t('Ajouter un coenseignant'),
                            message: t(
                                'Il pourra publier, inviter et corriger ses propres devoirs.'),
                            champs: (_) => [
                              ChampChoix('uid', t('Enseignant'), options: [
                                for (final p in equipe)
                                  if (!uids.contains(p.uid))
                                    (p.uid, p.nomComplet),
                              ]),
                            ],
                            bouton: t('Ajouter'),
                            action: 'classe.coenseignant',
                            donnees: (v) => {
                              'classeId': c.id,
                              'uid': v['uid'],
                              'ajouter': true
                            },
                            succes: t('Enseignant ajouté'),
                          ),
                      child: Text(t('Ajouter')))),
          for (final (i, uid) in uids.indexed)
            Row(children: [
              Avatar(i < noms.length ? noms[i] : ''),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(i < noms.length ? noms[i] : '',
                      style: TextStyle(color: context.textPrimaryColor))),
              if (uids.length > 1 && !c.archivee)
                IconButton(
                  tooltip: t('Retirer'),
                  onPressed: () async {
                    if (!await confirmer(context,
                        titre: t('Retirer cet enseignant ?'),
                        message: t(
                            'Ses publications restent dans la classe. Il n\'y a plus accès.'),
                        action: t('Retirer'),
                        danger: true)) {
                      return;
                    }
                    if (context.mounted) {
                      await _appeler(context, ref, 'classe.coenseignant',
                          {'classeId': c.id, 'uid': uid, 'ajouter': false});
                    }
                  },
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
            ]),
        ],
      ),
    );
  }

  static Future<void> _appeler(BuildContext context, WidgetRef ref,
      String action, Map<String, Object?> donnees) async {
    try {
      await appelerServeur(context, ref, action, donnees);
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
  }

  Future<void> _operation(
          BuildContext context, WidgetRef ref, Fiche p, String operation,
          [String groupe = '']) =>
      _appeler(context, ref, 'classe.participant', {
        'classeId': c.id,
        'uid': p.id,
        'operation': operation,
        if (groupe.isNotEmpty) 'groupe': groupe,
      });

  Widget _ligne(BuildContext context, WidgetRef ref, Fiche p) {
    final statut = p.texte('statut');
    final groupes = c.classe.textes('groupes');
    return LigneDonnee(
      avatar: Avatar(p.texte('nom')),
      titre: p.texte('nom'),
      detail: [p.texte('matricule'), p.texte('groupe')]
          .where((x) => x.isNotEmpty)
          .join(' · '),
      etiquettes: [
        if (statut == 'demande')
          Etiquette(t('Demande'), couleur: AppColors.warning),
        if (statut == 'exclu')
          Etiquette(t('Retiré'), couleur: AppColors.textHint),
      ],
      action: c.archivee
          ? null
          : statut == 'demande'
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: t('Accepter'),
                      onPressed: () => _operation(context, ref, p, 'accepter'),
                      icon: Icon(Icons.check_rounded,
                          color: context.encre(AppColors.success))),
                  IconButton(
                      tooltip: t('Refuser'),
                      onPressed: () => _operation(context, ref, p, 'refuser'),
                      icon: Icon(Icons.close_rounded,
                          color: context.encre(AppColors.danger))),
                ])
              : statut == 'exclu'
                  ? IconButton(
                      tooltip: t('Réintégrer'),
                      onPressed: () => _operation(context, ref, p, 'ajouter'),
                      icon: const Icon(Icons.undo_rounded))
                  : PopupMenuButton<void>(
                      tooltip: t('Plus d\'actions'),
                      itemBuilder: (_) => [
                        for (final g in groupes)
                          if (g != p.texte('groupe'))
                            PopupMenuItem(
                                onTap: () =>
                                    _operation(context, ref, p, 'groupe', g),
                                child: Text(
                                    t('Passer en {groupe}', {'groupe': g}))),
                        if (p.texte('groupe').isNotEmpty)
                          PopupMenuItem(
                              onTap: () =>
                                  _operation(context, ref, p, 'groupe'),
                              child: Text(t('Sans groupe'))),
                        PopupMenuItem(
                            onTap: () async {
                              if (await confirmer(context,
                                      titre: t('Retirer cet étudiant ?'),
                                      message: t(
                                          'Il perd l\'accès à la classe. Ses travaux et ses notes sont conservés.'),
                                      action: t('Retirer'),
                                      danger: true) &&
                                  context.mounted) {
                                await _operation(context, ref, p, 'exclure');
                              }
                            },
                            child: Text(t('Retirer de la classe'))),
                      ],
                    ),
    );
  }

  Future<void> _ajouter(BuildContext context, List<UserModel> promotion,
      List<Fiche> presents) async {
    final deja = {
      for (final p in presents)
        if (p.texte('statut') == 'actif') p.id,
    };
    final libres = [
      for (final u in promotion)
        if (u.statut == 'actif' && !deja.contains(u.uid)) (u.uid, u.nomComplet),
    ];
    if (libres.isEmpty) {
      afficherMessage(
          context, t('Toute la promotion est déjà dans la classe.'));
      return;
    }
    // Le serveur prend 200 personnes par envoi.
    final lot = libres.take(200).toList();
    await ouvrirFormulaire(
      context,
      titre: t('Ajouter des étudiants'),
      champs: (v) => [
        ChampOui(
            'tous',
            t('Toute la promotion ({n})', {
              'n': lot.length,
            })),
        if (v['tous'] != true)
          ChampPlusieurs('uids', t('Étudiants de la promotion'), options: lot),
      ],
      bouton: t('Ajouter'),
      action: 'classe.participant',
      donnees: (v) => {
        'classeId': c.id,
        'operation': 'ajouter',
        'uids': v['tous'] == true
            ? [for (final (uid, _) in lot) uid]
            : [...v['uids']! as Set<String>],
      },
      succes: t('Étudiants ajoutés'),
    );
  }

  Widget _moi(BuildContext context, WidgetRef ref) {
    final moi = ref
        .watch(
            dossierEtabProvider('classes/${c.id}/participants/${c.user.uid}'))
        .valueOrNull;
    return ListView(
      padding: margesPage(context, haut: 12),
      children: [
        TitreSection(t('Enseignants')),
        const SizedBox(height: 10),
        for (final n in c.classe.textes('enseignantsNoms')) ...[
          LigneDonnee(avatar: Avatar(n), titre: n),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
        CarteInfos(lignes: [
          (
            t('Mon groupe'),
            (moi?.texte('groupe') ?? '').isEmpty
                ? t('Sans groupe')
                : moi!.texte('groupe')
          ),
          (t('Dans la classe depuis'), jourDe(moi?.date('depuis'))),
        ]),
        const SizedBox(height: 12),
        BandeauInfo(t(
            'La liste des étudiants n\'est visible que des enseignants et de la scolarité.')),
      ],
    );
  }
}
