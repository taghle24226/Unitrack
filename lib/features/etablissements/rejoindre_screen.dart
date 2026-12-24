import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/widgets/formulaire.dart';
import '../../core/widgets/identite.dart';
import '../../core/widgets/liste_donnees.dart';
import '../../core/widgets/ui.dart';
import '../../models/etablissement_model.dart';
import '../../models/fiche.dart';

/// Demande d'accès avec le code de l'établissement, ou ouverture d'une
/// invitation dont on a copié le lien.
class RejoindreScreen extends ConsumerStatefulWidget {
  final String code;
  const RejoindreScreen({super.key, this.code = ''});

  @override
  ConsumerState<RejoindreScreen> createState() => _RejoindreScreenState();
}

class _RejoindreScreenState extends ConsumerState<RejoindreScreen>
    with SoumissionMixin {
  late final _code = TextEditingController(text: widget.code);
  Fiche? _etablissement;
  bool _enseignant = false;
  String _filiere = '', _niveau = '';

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  List<Filiere> get _filieres => [
        for (final f in _etablissement?.fiches('filieres') ?? const <Fiche>[])
          Filiere(f.texte('code'), f.texte('nom'), f.textes('niveaux')),
      ];

  Future<void> _chercher() async {
    final saisie = _code.text.trim();
    if (saisie.isEmpty) return;
    // Un lien d'invitation collé ici ouvre directement l'invitation.
    final lien = RegExp(r'/invitation/([\w-]+)').firstMatch(saisie);
    if (lien != null) {
      context.go('/invitation/${lien[1]}');
      return;
    }
    await soumettre(() async {
      final r = await ref
          .read(backendProvider)
          .appeler('public.etablissement', {'code': saisie});
      if (!mounted) return;
      setState(() {
        _etablissement = Fiche.reponse(r);
        final f = _filieres.firstOrNull;
        _filiere = f?.code ?? '';
        _niveau = f?.niveaux.firstOrNull ?? '';
      });
    }, succes: t('Établissement trouvé'), enLigne: true);
  }

  Future<void> _demander() async {
    final ok = await soumettre(
      () => appelerServeur(context, ref, 'adhesion.demander', {
        'code': _code.text.trim(),
        'role': _enseignant ? 'enseignant' : 'etudiant',
        if (!_enseignant) 'filiere': _filiere,
        if (!_enseignant) 'niveau': _niveau,
      }),
      succes: t('Demande envoyée à l\'établissement'),
      enLigne: true,
    );
    if (ok && mounted) context.go(AppRoutes.etablissements);
  }

  @override
  Widget build(BuildContext context) {
    final e = _etablissement;
    return Scaffold(
      appBar: barreApp(t('Rejoindre un établissement'),
          accueil: AppRoutes.etablissements),
      body: ListView(
        padding: margesPage(context, haut: 12),
        children: [
          TextField(
            controller: _code,
            textDirection: TextDirection.ltr,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: t('Code de l\'établissement ou lien d\'invitation'),
              helperText: t(
                  'La scolarité vous remet ce code. Une invitation arrive par email.'),
              helperMaxLines: 2,
              prefixIcon: const Icon(Icons.key_rounded),
            ),
            onChanged: (_) {
              if (e != null) setState(() => _etablissement = null);
            },
            onSubmitted: (_) => _chercher(),
          ),
          const SizedBox(height: 16),
          if (e == null)
            GradientButton(
                label: t('Continuer'), chargement: envoi, onPressed: _chercher)
          else ...[
            CarteInfos(lignes: [
              (t('Établissement'), e.texte('nom')),
              (t('Ville'), e.texte('ville')),
            ]),
            const SizedBox(height: 16),
            ChoixPastilles<bool>(
              options: [(false, t('Étudiant')), (true, t('Enseignant'))],
              valeur: _enseignant,
              onChange: (v) => setState(() => _enseignant = v),
            ),
            const SizedBox(height: 16),
            if (!_enseignant && _filieres.isEmpty)
              BandeauInfo(t(
                  'Cet établissement n\'a pas encore ouvert de formation. Revenez plus tard.'))
            else ...[
              if (!_enseignant)
                ChoixPromo(
                  catalogue: _filieres,
                  niveau: _niveau,
                  filiere: _filiere,
                  onChange: (n, f) => setState(() {
                    _niveau = n;
                    _filiere = f;
                  }),
                ),
              const SizedBox(height: 12),
              BandeauInfo(
                t('L\'établissement vérifie votre demande avant d\'ouvrir l\'accès.'),
                icone: Icons.verified_user_outlined,
              ),
              const SizedBox(height: 20),
              GradientButton(
                  label: t('Envoyer ma demande'),
                  chargement: envoi,
                  onPressed: _demander),
            ],
          ],
        ],
      ),
    );
  }
}
