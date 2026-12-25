import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/widgets/note_widgets.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/verre.dart';
import '../../models/fiche.dart';
import '../../services/auth_service.dart';
import '../../services/unitrack_repository.dart';
import '../scolarite/dossiers/dossiers.dart';
import 'classe_screen.dart';

/// Annonces de la classe, les épinglées d'abord.
class FilClasse extends ConsumerWidget {
  final ContexteClasse c;
  const FilClasse(this.c, {super.key});

  Future<void> _publier(BuildContext context, WidgetRef ref) =>
      ouvrirFormulaire(
        context,
        titre: t('Nouvelle annonce'),
        champs: (v) => [
          ChampTexte('texte', t('Message'), lignes: 5, max: 5000),
          ChampOui('commentaires', t('Autoriser les commentaires'),
              initiale: true),
          ChampOui('epingle', t('Épingler en haut du fil')),
          ChampOui('plus_tard', t('Publier plus tard')),
          if (v['plus_tard'] == true) ...[
            ChampDate('jour', t('Jour')),
            ChampNombre('heure', t('Heure'), initiale: 8, max: 23),
          ],
        ],
        bouton: t('Publier'),
        enregistrer: (v) => ref.read(repositoryProvider).publierAnnonce(
              c.id,
              texte: '${v['texte']}'.trim(),
              auteurId: c.user.uid,
              auteurNom: c.user.nomComplet,
              publieLe: v['plus_tard'] == true
                  ? DateTime.parse('${v['jour']}')
                      .add(Duration(hours: v['heure']! as int))
                  : null,
              commentaires: v['commentaires'] == true,
              epingle: v['epingle'] == true,
            ),
        succes: t('Annonce enregistrée'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: c.prof && !c.archivee
            ? FloatingActionButton.extended(
                onPressed: () => _publier(context, ref),
                icon: const Icon(Icons.campaign_rounded),
                label: Text(t('Annonce')))
            : null,
        body: VueAsync(
          valeur: ref.watch(annoncesProvider(c.id)),
          reessayer: () => ref.invalidate(annoncesProvider(c.id)),
          contenu: (l) {
            if (l.isEmpty) {
              return EtatVide(
                  icone: Icons.campaign_rounded,
                  titre: t('Aucune annonce'),
                  message: c.prof
                      ? t('Publiez un premier message à la classe.')
                      : t('Les annonces de l\'enseignant apparaîtront ici.'));
            }
            final marges = margesPage(context, haut: 12);
            return ListView(
              padding: marges.copyWith(bottom: marges.bottom + 72),
              children: [
                for (final a in [
                  ...l.where((a) => a.oui('epingle')),
                  ...l.where((a) => !a.oui('epingle')),
                ])
                  _Annonce(c, a),
              ],
            );
          },
        ),
      );
}

class _Annonce extends ConsumerWidget {
  final ContexteClasse c;
  final Fiche a;
  const _Annonce(this.c, this.a);

  Future<void> _faire(
      BuildContext context, Future<void> Function() operation) async {
    try {
      await ecrire(operation());
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final depot = ref.read(repositoryProvider);
    final publie = a.date('publieLe');
    final programmee =
        publie != null && publie.isAfter(ref.watch(horlogeProvider)());
    return Carte(
      margin: const EdgeInsets.only(bottom: 12),
      bordure: a.oui('epingle') ? context.accent.withAlpha(90) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Avatar(a.texte('auteurNom')),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.texte('auteurNom'),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor)),
                  Text(
                      programmee
                          ? t('Publication prévue : {date}',
                              {'date': momentDe(publie)})
                          : momentDe(publie),
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondaryColor)),
                ],
              ),
            ),
            if (a.oui('epingle'))
              Icon(Icons.push_pin_rounded,
                  size: 18,
                  color: context.accent,
                  semanticLabel: t('Épinglée')),
            if (c.prof && !c.archivee)
              PopupMenuButton<void>(
                tooltip: t('Plus d\'actions'),
                itemBuilder: (_) => [
                  PopupMenuItem(
                      onTap: () => _faire(
                          context,
                          () => depot.modifierAnnonce(
                              c.id, a.id, {'epingle': !a.oui('epingle')})),
                      child: Text(a.oui('epingle')
                          ? t('Désépingler')
                          : t('Épingler en haut du fil'))),
                  PopupMenuItem(
                      onTap: () => _faire(
                          context,
                          () => depot.modifierAnnonce(c.id, a.id,
                              {'commentaires': !a.oui('commentaires')})),
                      child: Text(a.oui('commentaires')
                          ? t('Fermer les commentaires')
                          : t('Autoriser les commentaires'))),
                  PopupMenuItem(
                      onTap: () async {
                        if (await confirmer(context,
                                titre: t('Supprimer cette annonce ?'),
                                message:
                                    t('Elle disparaît pour toute la classe.'),
                                action: t('Supprimer'),
                                danger: true) &&
                            context.mounted) {
                          await _faire(
                              context, () => depot.retirerAnnonce(c.id, a.id));
                        }
                      },
                      child: Text(t('Supprimer'))),
                ],
              ),
          ]),
          const SizedBox(height: 12),
          TexteLibre(a.texte('texte'),
              style: TextStyle(
                  fontSize: 14, height: 1.5, color: context.textPrimaryColor)),
          // La scolarité ne lit pas les échanges de la classe.
          if (!programmee && (c.prof || c.etudiant)) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    ouvrirPanneau<void>(context, (_) => _Commentaires(c, a.id)),
                icon: const Icon(Icons.comment_rounded, size: 18),
                label: Text(a.oui('commentaires')
                    ? t('Commentaires')
                    : t('Commentaires fermés')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Commentaires extends ConsumerStatefulWidget {
  final ContexteClasse c;
  final String annonceId;
  const _Commentaires(this.c, this.annonceId);

  @override
  ConsumerState<_Commentaires> createState() => _CommentairesState();
}

class _CommentairesState extends ConsumerState<_Commentaires> {
  final _champ = TextEditingController();
  bool _envoi = false;

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _faire(Future<void> Function() operation) async {
    setState(() => _envoi = true);
    try {
      await ecrire(operation());
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final depot = ref.read(repositoryProvider);
    final cle = (classe: c.id, annonce: widget.annonceId);
    final annonce = ref
        .watch(annoncesProvider(c.id))
        .valueOrNull
        ?.where((a) => a.id == widget.annonceId)
        .firstOrNull;
    final ouverts =
        !c.archivee && (c.prof || (annonce?.oui('commentaires') ?? false));
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 +
              MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TitreSection(t('Commentaires')),
          const SizedBox(height: 10),
          Flexible(
            child: VueAsync(
              valeur: ref.watch(commentairesProvider(cle)),
              reessayer: () => ref.invalidate(filCommentairesProvider(cle)),
              contenu: (f) => f.elements.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(t('Aucun commentaire pour le moment.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.textSecondaryColor)))
                  // Ouvert sur le plus récent : remonter fait lire la suite
                  // sans déplacer ce qui est affiché.
                  : ListView.builder(
                      reverse: true,
                      shrinkWrap: true,
                      itemCount: f.elements.length + (f.encore ? 1 : 0),
                      itemBuilder: (context, i) => i == f.elements.length
                          ? Center(
                              child: TextButton(
                                onPressed: f.charge
                                    ? null
                                    : ref
                                        .read(filCommentairesProvider(cle))
                                        .precedents,
                                child: Text(f.charge
                                    ? t('Chargement')
                                    : t('Voir les précédents')),
                              ),
                            )
                          : _ligne(
                              f.elements[f.elements.length - 1 - i], depot)),
            ),
          ),
          if (ouverts) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _champ,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: InputDecoration(
                      labelText: t('Votre commentaire'), counterText: ''),
                ),
              ),
              IconButton(
                tooltip: t('Envoyer'),
                onPressed: _envoi
                    ? null
                    : () {
                        final texte = _champ.text.trim();
                        if (texte.isEmpty) return;
                        _champ.clear();
                        _faire(() => depot.commenter(c.id, widget.annonceId,
                            texte: texte,
                            auteurId: c.user.uid,
                            auteurNom: c.user.nomComplet));
                      },
                icon: Icon(Icons.send_rounded, color: context.accent),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _ligne(Fiche x, UniTrackRepository depot) {
    final masque = x.oui('masque');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Avatar(x.texte('auteurNom'), rayon: 14),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  [
                    x.texte('auteurNom'),
                    momentDe(x.date('le')),
                    if (masque) t('masqué'),
                  ].where((e) => e.isNotEmpty).join(' · '),
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
              TexteLibre(x.texte('texte'),
                  style: TextStyle(
                      fontSize: 14,
                      color: masque
                          ? context.textSecondaryColor
                          : context.textPrimaryColor)),
            ],
          ),
        ),
        if (widget.c.prof)
          IconButton(
            tooltip: masque
                ? t('Réafficher le commentaire')
                : t('Masquer le commentaire'),
            onPressed: _envoi
                ? null
                : () => _faire(() => depot.masquerCommentaire(
                    widget.c.id, widget.annonceId, x.id, !masque)),
            icon: Icon(
                masque
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                size: 18),
          ),
      ]),
    );
  }
}
