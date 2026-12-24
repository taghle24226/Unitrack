import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/l10n/langue.dart';
import '../../core/utils/libelles.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/partage.dart';
import '../../core/widgets/ui.dart';
import '../../models/fiche.dart';
import '../auth/providers/session_provider.dart';
import 'clients_screen.dart';
import 'console_commun.dart';

const _permissions = [
  'etablissements', 'offres', 'facturation', 'assistance', 'audit' //
];

String libellePermission(String p) => switch (p) {
      'proprietaire' => t('Propriétaire'),
      'etablissements' => t('Établissements'),
      'offres' => t('Offres'),
      'facturation' => t('Facturation'),
      'assistance' => t('Assistance'),
      'audit' => t('Audit'),
      _ => p,
    };

/// Société, équipe, messages, journal et outils de démonstration.
class ParametresConsoleScreen extends ConsumerStatefulWidget {
  final String? vue;
  const ParametresConsoleScreen({super.key, this.vue});

  @override
  ConsumerState<ParametresConsoleScreen> createState() =>
      _ParametresConsoleScreenState();
}

class _ParametresConsoleScreenState
    extends ConsumerState<ParametresConsoleScreen> {
  late String _vue;

  bool _peut(String x) {
    final p = ref.read(currentUserProvider).valueOrNull?.plateforme ?? {};
    return p.contains('proprietaire') || p.contains(x);
  }

  bool get _proprietaire => _peut('proprietaire');

  @override
  void initState() {
    super.initState();
    _vue = widget.vue ?? (_proprietaire ? 'societe' : 'journal');
  }

  Widget _onglets() => ChoixPastilles<String>(
        options: [
          if (_proprietaire) ('societe', t('Société')),
          if (_proprietaire) ('equipe', t('Équipe')),
          if (_peut('etablissements')) ('messages', t('Messages')),
          if (_peut('audit')) ('journal', t('Journal')),
          if (AppConfig.emulateurs && _proprietaire)
            ('demo', t('Démonstration')),
        ],
        valeur: _vue,
        onChange: (v) => setState(() => _vue = v),
      );

  Future<void> _membre(Fiche? m) => ouvrirFormulaire(
        context,
        titre: m == null ? t('Ajouter un membre') : m.texte('nom'),
        message: t(
            'La personne doit déjà avoir un compte. La console lui demandera un second facteur.'),
        champs: (_) => [
          ChampTexte('nom', t('Nom'),
              initiale: m?.texte('nom') ?? '', max: 100),
          if (m == null) ChampTexte('email', t('Email'), email: true),
          ChampPlusieurs('permissions', t('Permissions'),
              initiale: m?.textes('permissions') ?? const [],
              options: [
                for (final p in _permissions) (p, libellePermission(p))
              ]),
          if (m != null)
            ChampOui('actif', t('Accès ouvert'), initiale: m.oui('actif')),
        ],
        bouton: t('Enregistrer'),
        action: 'plateforme.equipe',
        donnees: (v) => {
          'nom': v['nom'],
          'email': m?.texte('email') ?? v['email'],
          'permissions': [...v['permissions']! as Set<String>],
          'actif': v['actif'] ?? true,
        },
        succes: t('Équipe mise à jour'),
      );

  @override
  Widget build(BuildContext context) => PageConsole(
        titre: t('Paramètres et audit'),
        actions: [
          if (_vue == 'journal')
            BoutonExport(
              nom: 'journal',
              colonnes: [
                t('Date'), t('Opération'), t('Personne'), //
                t('Établissement'), t('Élément'), t('Détail'),
              ],
              lignes: () => [
                for (final j
                    in ref.read(consoleListeProvider('journal')).valueOrNull ??
                        const <Fiche>[])
                  [
                    momentTexte(j.date('le')),
                    libelleOperation(j.texte('action')),
                    j.texte('email'),
                    j.texte('institutionId'),
                    j.texte('cible'),
                    '${j.champ('detail') ?? ''}',
                  ],
              ],
            ),
        ],
        boutonFlottant: _vue == 'equipe'
            ? FloatingActionButton.extended(
                onPressed: () => _membre(null),
                icon: const Icon(Icons.person_add_alt_rounded),
                label: Text(t('Membre')))
            : null,
        contenu: (context) => switch (_vue) {
          'societe' => _simple(context, [const _Societe()]),
          'demo' => _simple(context, [const _Demo()]),
          _ => _liste(),
        },
      );

  Widget _simple(BuildContext context, List<Widget> contenu) => ListView(
        padding: margesPage(context, sousBarre: true),
        children: [_onglets(), const SizedBox(height: 16), ...contenu],
      );

  Widget _liste() {
    final vue = _vue;
    final collection = vue == 'messages' ? 'courriels' : vue;
    return VueAsync(
      valeur: ref.watch(consoleListeProvider(collection)),
      reessayer: () => ref.invalidate(consoleListeProvider(collection)),
      contenu: (l) => ListeDonnees<Fiche>(
        key: ValueKey(vue),
        cle: 'console-$vue',
        colonne: colonneConsole,
        elements: l,
        entete: [
          _onglets(),
          const SizedBox(height: 12),
          if (vue == 'messages') ...[
            BandeauInfo(t(
                'Aucun service d\'envoi n\'est branché. Transmettez vous-même chaque message, puis notez-le comme transmis.')),
            const SizedBox(height: 12),
          ],
          if (vue == 'journal') ...[
            BandeauInfo(t(
                'Écrit par le serveur seulement. Personne ne peut le modifier ni l\'effacer depuis l\'application.')),
            const SizedBox(height: 12),
          ],
        ],
        texte: (f) => [
          f.texte('nom'), f.texte('email'), f.texte('a'), f.texte('sujet'), //
          libelleOperation(f.texte('action')), f.texte('detail.numero'),
        ].join(' '),
        filtres: [
          if (vue == 'messages')
            Filtre(
                'statut',
                t('État'),
                [
                  for (final s in ['aEnvoyer', 'transmis', 'simule'])
                    (s, etatAffiche(s).$1),
                ],
                (f, v) => f.texte('statut') == v),
          if (vue == 'journal')
            Filtre(
                'famille',
                t('Domaine'),
                [
                  ('paiement', t('Paiements')),
                  ('facture', t('Factures')),
                  ('contrat', t('Contrats')),
                  ('etablissement', t('Établissements')),
                  ('acces', t('Accès de diagnostic')),
                  ('equipe', t('Équipe')),
                ],
                (f, v) => f.texte('action').startsWith('$v.')),
        ],
        vide:
            EtatVide(icone: Icons.policy_rounded, titre: t('Rien à afficher')),
        ligne: (context, f) => switch (vue) {
          'equipe' => LigneDonnee(
              icone: Icons.person_rounded,
              titre: f.texte('nom').isEmpty ? f.texte('email') : f.texte('nom'),
              detail:
                  '${f.texte('email')}\n${f.textes('permissions').map(libellePermission).join(' · ')}',
              etiquettes: [
                EtiquetteEtat(f.oui('actif') ? 'actif' : 'suspendu')
              ],
              onTap: f.textes('permissions').contains('proprietaire')
                  ? null
                  : () => _membre(f),
            ),
          'messages' => _Message(f),
          _ => LigneJournal(f),
        },
      ),
    );
  }
}

class _Societe extends ConsumerWidget {
  const _Societe();

  static List<(String, String)> _champs() => [
        ('nom', t('Raison sociale')),
        ('adresse', t('Adresse')),
        ('pays', t('Pays')),
        ('email', t('Email')),
        ('telephone', t('Téléphone')),
        ('identifiant', t('Identifiant fiscal ou registre')),
        ('banque', t('Banque')),
        ('compte', t('Compte pour les virements')),
        ('mentions', t('Mentions à imprimer sur les factures')),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) => VueAsync(
        valeur:
            ref.watch(consoleFicheProvider('plateforme/v1/parametres/societe')),
        contenu: (s) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s == null) ...[
              BandeauInfo(t(
                  'Renseignez votre société avant d\'émettre une facture : ses coordonnées y sont recopiées et n\'y changent plus.')),
              const SizedBox(height: 12),
            ],
            CarteInfos(
              titre: t('Votre société'),
              lignes: [
                for (final (c, l) in _champs()) (l, s?.texte(c) ?? ''),
              ],
              actions: [
                FilledButton(
                  onPressed: () => ouvrirFormulaire(
                    context,
                    titre: t('Votre société'),
                    message: t(
                        'UniTrack n\'ajoute ni taxe ni mention d\'office : indiquez celles que votre comptable a validées.'),
                    champs: (_) => [
                      for (final (c, l) in _champs())
                        ChampTexte(c, l,
                            initiale: s?.texte(c) ?? '',
                            requis: c == 'nom',
                            max: 500,
                            email: c == 'email',
                            lignes: c == 'mentions' ? 3 : 1),
                    ],
                    bouton: t('Enregistrer'),
                    action: 'plateforme.societe',
                    donnees: (v) => v,
                    succes: t('Société enregistrée'),
                  ),
                  child: Text(s == null ? t('Renseigner') : t('Modifier')),
                ),
              ],
            ),
          ],
        ),
      );
}

class _Message extends StatelessWidget {
  final Fiche c;
  const _Message(this.c);

  /// Message complet, prêt à coller dans un courriel.
  String get _texte => [
        c.texte('corps'),
        if (c.texte('lien').isNotEmpty) lienPublic(c.texte('lien')),
      ].join('\n\n');

  @override
  Widget build(BuildContext context) => LigneDonnee(
        icone: Icons.outgoing_mail,
        titre: c.texte('sujet'),
        detail: '${c.texte('a')} · ${momentTexte(c.date('creeLe'))}',
        etiquettes: [EtiquetteEtat(c.texte('statut'))],
        action: PopupMenuButton<VoidCallback>(
          tooltip: t('Plus d\'actions'),
          onSelected: (f) => f(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: () async {
                await Clipboard.setData(ClipboardData(text: _texte));
                if (context.mounted) {
                  afficherMessage(context, t('Message copié'));
                }
              },
              child: Text(t('Copier le message')),
            ),
            if (c.texte('statut') == 'aEnvoyer')
              PopupMenuItem(
                value: () => ouvrirFormulaire(
                  context,
                  titre: t('Message transmis ?'),
                  champs: (_) => const [],
                  bouton: t('Noter comme transmis'),
                  action: 'plateforme.courriel',
                  donnees: (_) => {'courrielId': c.id},
                  succes: t('Message noté'),
                ),
                child: Text(t('Noter comme transmis')),
              ),
          ],
        ),
      );
}

/// Horloge et échéances, sur les émulateurs seulement.
class _Demo extends StatelessWidget {
  const _Demo();

  @override
  Widget build(BuildContext context) => CarteInfos(
        titre: t('Outils de démonstration'),
        lignes: [
          (
            t('Horloge'),
            t('Avance la date vue par le serveur, pour montrer un renouvellement, un délai de grâce ou une expiration.')
          ),
          (
            t('Échéances'),
            t('Lance le contrôle quotidien des contrats et des devis.')
          ),
        ],
        actions: [
          OutlinedButton(
            onPressed: () => ouvrirFormulaire(
              context,
              titre: t('Avancer l\'horloge'),
              champs: (_) => [
                ChampNombre('jours', t('Jours d\'avance sur aujourd\'hui'),
                    initiale: 0, max: 3650),
              ],
              bouton: t('Régler'),
              action: 'plateforme.horloge',
              donnees: (v) => v,
              succes: t('Horloge réglée'),
            ),
            child: Text(t('Avancer l\'horloge')),
          ),
          FilledButton(
            onPressed: () => ouvrirFormulaire(
              context,
              titre: t('Contrôler les échéances ?'),
              champs: (_) => const [],
              bouton: t('Lancer'),
              action: 'plateforme.echeances',
              donnees: (_) => const {},
              succes: t('Échéances contrôlées'),
            ),
            child: Text(t('Contrôler les échéances')),
          ),
        ],
      );
}
