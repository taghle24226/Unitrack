import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/utils/libelles.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/panneau_formulaire.dart';
import '../../core/widgets/ui.dart';
import '../../models/etablissement_model.dart';
import '../../models/fiche.dart';
import '../plateforme/console_commun.dart';

/// Champ de code et recherche, communs aux deux pages publiques.
class _Recherche extends StatelessWidget {
  final TextEditingController code;
  final String label, aide;
  final bool chargement;
  final VoidCallback chercher;
  const _Recherche(
      {required this.code,
      required this.label,
      required this.aide,
      required this.chargement,
      required this.chercher});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: code,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            decoration: InputDecoration(
                labelText: label,
                helperText: aide,
                helperMaxLines: 3,
                prefixIcon: const Icon(Icons.key_rounded)),
            onSubmitted: (_) => chercher(),
          ),
          const SizedBox(height: 16),
          GradientButton(
              label: t('Continuer'),
              chargement: chargement,
              onPressed: chercher),
        ],
      );
}

/// Candidature d'un futur étudiant, sans compte ni paiement.
class CandidatureScreen extends ConsumerStatefulWidget {
  final String code;
  const CandidatureScreen({super.key, this.code = ''});

  @override
  ConsumerState<CandidatureScreen> createState() => _CandidatureScreenState();
}

class _CandidatureScreenState extends ConsumerState<CandidatureScreen>
    with SoumissionMixin {
  late final _code = TextEditingController(text: widget.code);
  Fiche? _etablissement;
  String? _numero;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _chercher() => soumettre(() async {
        final r = await ref
            .read(backendProvider)
            .appeler('public.etablissement', {'code': _code.text.trim()});
        if (mounted) setState(() => _etablissement = Fiche.reponse(r));
      }, succes: t('Établissement trouvé'), enLigne: true);

  Future<void> _candidater(List<Filiere> filieres) async {
    final r = await ouvrirFormulaire(
      context,
      titre: t('Ma candidature'),
      message: t(
          'Votre dossier n\'est lu que par la scolarité de cet établissement.'),
      champs: (v) {
        final f = filieres.where((f) => f.code == v['filiere']).firstOrNull;
        return [
          ChampTexte('prenom', t('Prénom'), max: 100),
          ChampTexte('nom', t('Nom'), max: 100),
          ChampTexte('email', t('Email'), email: true),
          ChampTexte('telephone', t('Téléphone'), requis: false, max: 30),
          ChampChoix('filiere', t('Filière'),
              options: [for (final f in filieres) (f.code, f.label)]),
          ChampChoix('niveau', t('Niveau'),
              options: [for (final n in f?.niveaux ?? const []) (n, n)]),
          ChampTexte('message', t('Votre parcours'),
              requis: false, max: 2000, lignes: 5),
        ];
      },
      bouton: t('Envoyer ma candidature'),
      action: 'public.candidature',
      donnees: (v) => {'code': _code.text.trim(), ...v},
    );
    if (r != null && mounted) setState(() => _numero = '${r['numero']}');
  }

  @override
  Widget build(BuildContext context) {
    final e = _etablissement;
    final filieres = [
      for (final f in e?.fiches('filieres') ?? const <Fiche>[])
        Filiere(f.texte('code'), f.texte('nom'), f.textes('niveaux')),
    ];
    return Scaffold(
      appBar: barreApp(t('Candidature'), accueil: AppRoutes.splash),
      body: ListView(
        padding: margesPage(context, haut: 12),
        children: [
          if (_numero != null)
            EtatVide(
              icone: Icons.mark_email_read_rounded,
              titre: t('Candidature envoyée'),
              message: t(
                  'Numéro de dossier : {numero}. {nom} vous répondra par email.',
                  {'numero': _numero, 'nom': e?.texte('nom')}),
            )
          else ...[
            _Recherche(
                code: _code,
                label: t('Code de l\'établissement'),
                aide: t(
                    'L\'établissement le communique sur son site ou à l\'accueil.'),
                chargement: envoi,
                chercher: _chercher),
            if (e != null) ...[
              const SizedBox(height: 20),
              CarteInfos(titre: e.texte('nom'), lignes: [
                (t('Ville'), e.texte('ville')),
                (
                  t('Formations'),
                  filieres.map((f) => f.label).join('\n'),
                ),
              ], actions: [
                FilledButton(
                    onPressed:
                        filieres.isEmpty ? null : () => _candidater(filieres),
                    child: Text(t('Déposer ma candidature'))),
              ]),
              if (filieres.isEmpty) ...[
                const SizedBox(height: 12),
                BandeauInfo(t(
                    'Cet établissement n\'a pas encore ouvert de formation. Revenez plus tard.')),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

/// Contrôle d'un certificat : compare le papier avec le registre.
class VerifierScreen extends ConsumerStatefulWidget {
  final String code;
  const VerifierScreen({super.key, this.code = ''});

  @override
  ConsumerState<VerifierScreen> createState() => _VerifierScreenState();
}

class _VerifierScreenState extends ConsumerState<VerifierScreen>
    with SoumissionMixin {
  late final _code = TextEditingController(text: widget.code);
  Fiche? _document;

  @override
  void initState() {
    super.initState();
    if (widget.code.isNotEmpty) Future(_chercher);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _chercher() async {
    if (!mounted) return;
    setState(() => _document = null);
    await soumettre(() async {
      final r = await ref.read(backendProvider).appeler(
          'public.verification', {'code': _code.text.trim().toUpperCase()});
      if (mounted) setState(() => _document = Fiche.reponse(r));
    }, succes: t('Document trouvé'), enLigne: true);
  }

  @override
  Widget build(BuildContext context) {
    final d = _document;
    return Scaffold(
      appBar: barreApp(t('Vérifier un document'), accueil: AppRoutes.splash),
      body: ListView(
        padding: margesPage(context, haut: 12),
        children: [
          _Recherche(
              code: _code,
              label: t('Code de vérification'),
              aide: t('Il est imprimé en bas du document, sous le QR code.'),
              chargement: envoi,
              chercher: _chercher),
          if (d != null) ...[
            const SizedBox(height: 20),
            d.texte('statut') == 'valide'
                ? BandeauInfo(
                    t(
                        'Document authentique. Comparez ces informations avec le papier.'),
                    icone: Icons.verified_rounded,
                    couleur: AppColors.success)
                : BandeauErreur(
                    t('Ce document a été annulé par l\'établissement.')),
            const SizedBox(height: 12),
            CarteInfos(lignes: [
              (t('Établissement'), d.texte('etablissement')),
              (t('Document'), libelleDocument(d.texte('type'))),
              (t('Numéro'), d.texte('numero')),
              (t('Titulaire'), d.texte('titulaire')),
              (t('Année'), d.texte('annee')),
              (t('Émis le'), jourTexte(d.date('emisLe'))),
            ]),
          ],
        ],
      ),
    );
  }
}
