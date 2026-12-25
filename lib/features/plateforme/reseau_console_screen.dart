import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../../services/auth_service.dart';
import '../auth/providers/session_provider.dart';
import '../recrutement/domain/reseau.dart' show libelleMotifSignalement;
import '../settings/aide.dart' show libelleParcours;
import 'console_commun.dart';
import 'etat_technique.dart';

final _reseauProvider = FutureProvider.autoDispose<Fiche>((ref) async =>
    Fiche.reponse(
        await ref.watch(backendProvider).appeler('plateforme.reseau')));

/// Réseau de vacations vu de la plateforme : des totaux, l'état des envois et
/// les demandes d'aide. Ni CV, ni message, ni nom d'enseignant.
class ReseauConsoleScreen extends ConsumerWidget {
  const ReseauConsoleScreen({super.key});

  Future<void> _regler(
      BuildContext context, WidgetRef ref, Fiche config) async {
    await ouvrirFormulaire(
      context,
      titre: t('Régler le réseau'),
      message: t(
          'Fermé, plus aucune annonce ni message ne part. Rien n\'est supprimé.'),
      champs: (_) => [
        ChampOui('actif', t('Réseau ouvert'), initiale: config.oui('actif')),
        ChampNombre('cvMaxMo', t('Taille maximale d\'un CV, en Mo'),
            initiale: config.entier('cvMaxMo'), min: 1, max: 7),
        ChampNombre('cvJours', t('Conservation d\'un CV, en jours'),
            initiale: config.entier('cvJours'), min: 30, max: 1095),
      ],
      bouton: t('Enregistrer'),
      action: 'plateforme.reseau.regler',
      succes: t('Réglages enregistrés.'),
    );
    ref.invalidate(_reseauProvider);
  }

  Future<void> _repondre(BuildContext context, WidgetRef ref, Fiche a) async {
    await ouvrirFormulaire(
      context,
      titre: t('Répondre à la demande'),
      message: a.texte('message'),
      champs: (_) => [
        ChampTexte('reponse', t('Réponse'), lignes: 4, max: 1000),
      ],
      bouton: t('Envoyer'),
      action: 'plateforme.aide.repondre',
      donnees: (v) => {'id': a.id, 'reponse': v['reponse']},
      succes: t('Réponse envoyée.'),
    );
    ref.invalidate(_reseauProvider);
  }

  Future<void> _traiter(BuildContext context, WidgetRef ref, String id) async {
    try {
      await appelerServeur(
          context, ref, 'plateforme.reseau.signalement', {'id': id});
    } catch (e) {
      if (context.mounted) {
        afficherMessage(context, messageErreur(e), erreur: true);
      }
    }
    ref.invalidate(_reseauProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proprietaire = ref
            .watch(currentUserProvider)
            .valueOrNull
            ?.plateforme
            .contains('proprietaire') ??
        false;
    return PageConsole(
      titre: t('Réseau de vacations'),
      contenu: (context) => VueAsync(
        valeur: ref.watch(_reseauProvider),
        reessayer: () => ref.invalidate(_reseauProvider),
        contenu: (r) {
          final config = r.sous('config');
          return ListView(
            padding:
                margesPage(context, sousBarre: true, colonne: colonneConsole),
            children: [
              CarteInfos(
                titre: t('Activité'),
                lignes: [
                  (t('Réseau'), config.oui('actif') ? t('Ouvert') : t('Fermé')),
                  for (final (libelle, cle) in [
                    (t('Établissements participants'), 'etablissements'),
                    (t('Enseignants abonnés'), 'abonnes'),
                    (t('Disponibilités publiées'), 'disponibilites'),
                    (t('Offres ouvertes'), 'offres'),
                    (t('Discussions'), 'fils'),
                    (t('Missions confirmées'), 'engagements'),
                  ])
                    (libelle, '${r.entier(cle)}'),
                  (
                    t('Conservation d\'un CV, en jours'),
                    '${config.entier('cvJours')}'
                  ),
                ],
                actions: [
                  if (proprietaire)
                    FilledButton(
                        onPressed: () => _regler(context, ref, config),
                        child: Text(t('Régler'))),
                ],
              ),
              const SizedBox(height: 20),
              const EtatTechnique(),
              const SizedBox(height: 20),
              CarteListe(
                titre: t('Signalements'),
                vide: t('Aucun signalement à traiter.'),
                lignes: [
                  for (final s in r.fiches('signalements'))
                    LigneDonnee(
                      icone: Icons.flag_outlined,
                      titre: libelleMotifSignalement(s.texte('motif')),
                      detail: [
                        s.texte('etablissement'),
                        s.texte('parCote') == 'enseignant'
                            ? t('signalé par un enseignant')
                            : t('signalé par l\'établissement'),
                        momentTexte(s.date('le')),
                      ].where((x) => x.isNotEmpty).join(' · '),
                      action: TextButton(
                          onPressed: () => _traiter(context, ref, s.id),
                          child: Text(t('Marquer traité'))),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              CarteListe(
                titre: t('Demandes d\'aide'),
                vide: t('Aucune demande en attente.'),
                lignes: [
                  for (final a in r.fiches('aides'))
                    CarteInfos(
                      titre: libelleParcours(a.texte('parcours')),
                      lignes: [
                        for (final (libelle, valeur) in [
                          (t('Message'), a.texte('message')),
                          (t('Référence'), a.texte('reference')),
                          (t('Version'), a.texte('diagnostic.version')),
                          (t('Système'), a.texte('diagnostic.plateforme')),
                          (t('Page'), a.texte('diagnostic.ecran')),
                          (t('Reçue'), momentTexte(a.date('le'))),
                        ])
                          if (valeur.isNotEmpty) (libelle, valeur),
                      ],
                      actions: [
                        FilledButton(
                            onPressed: () => _repondre(context, ref, a),
                            child: Text(t('Répondre'))),
                      ],
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
