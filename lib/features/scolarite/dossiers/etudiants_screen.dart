import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/libelles.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/liste_donnees.dart';
import '../../../core/widgets/panneau_formulaire.dart';
import '../../../core/widgets/partage.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/etablissement_model.dart';
import '../../../models/fiche.dart';
import '../../../services/auth_service.dart';
import '../../../services/tableur.dart';
import '../../auth/providers/session_provider.dart';
import 'dossiers.dart';

/// Filière, puis niveau de cette filière.
List<Champ> champsPromotion(List<Filiere> filieres, Valeurs v,
    {String filiere = '', String niveau = '', String groupe = ''}) {
  final f =
      filieres.where((f) => f.code == (v['filiere'] ?? filiere)).firstOrNull;
  return [
    ChampChoix('filiere', t('Filière'),
        initiale: filiere.isEmpty ? null : filiere,
        options: [
          for (final f in filieres)
            if (f.active) (f.code, f.label),
        ]),
    ChampChoix('niveau', t('Niveau'),
        initiale: niveau.isEmpty ? null : niveau,
        options: [for (final n in f?.niveaux ?? const []) (n, n)]),
    ChampTexte('groupe', t('Groupe'), initiale: groupe, requis: false, max: 40),
  ];
}

/// Registre des étudiants inscrits.
class EtudiantsScreen extends ConsumerStatefulWidget {
  const EtudiantsScreen({super.key});

  @override
  ConsumerState<EtudiantsScreen> createState() => _EtudiantsScreenState();
}

class _EtudiantsScreenState extends ConsumerState<EtudiantsScreen> {
  String _promo = '';

  Future<void> _ajouter(List<Filiere> filieres) => ouvrirFormulaire(
        context,
        titre: t('Inscrire un étudiant'),
        message: t(
            'Une invitation est préparée pour son adresse. Sans matricule, le prochain numéro est attribué.'),
        champs: (v) => [
          ChampTexte('prenom', t('Prénom'), max: 100),
          ChampTexte('nom', t('Nom'), max: 100),
          ChampTexte('email', t('Email'), email: true),
          ChampTexte('matricule', t('Matricule'),
              requis: false, max: 40, code: true),
          ...champsPromotion(filieres, v),
        ],
        bouton: t('Inscrire'),
        action: 'etudiants.importer',
        donnees: (v) => {
          'lignes': [
            {...v, 'ligne': 1},
          ],
          'simulation': false,
        },
      ).then((r) {
        if (r == null || !mounted) return;
        final erreur = Fiche.reponse(r).fiches('erreurs').firstOrNull;
        erreur == null
            ? afficherMessage(context, t('Étudiant inscrit'))
            : afficherMessage(context, messageImport(erreur), erreur: true);
      });

  @override
  Widget build(BuildContext context) {
    final gere =
        ref.watch(currentUserProvider).valueOrNull?.peut('etudiants.gerer') ??
            false;
    final filieres = ref.watch(filieresProvider).valueOrNull ?? const [];
    final etab = ref.watch(etablissementProvider).valueOrNull;
    final effectif = ref
        .watch(dossierEtabProvider('compteurs/effectifs'))
        .valueOrNull
        ?.entier('etudiants');
    final liste = ref.watch(dossiersEtabProvider(tous('inscriptions', _promo)));
    return PageListe(
      titre: t('Étudiants'),
      accueil: AppRoutes.dashboardScolarite,
      actions: [
        BoutonExport(
          nom: 'etudiants',
          colonnes: [
            t('Matricule'), t('Nom'), t('Prénom'), t('Email'), //
            t('Filière'), t('Niveau'), t('Groupe'), t('État'),
          ],
          lignes: () => [
            for (final i in liste.valueOrNull ?? const <Fiche>[])
              [
                i.id, i.texte('nom'), i.texte('prenom'), i.texte('email'), //
                i.texte('filiere'), i.texte('niveau'), i.texte('groupe'),
                etatAffiche(i.texte('statut')).$1,
              ],
          ],
        ),
        if (gere)
          IconButton(
              tooltip: t('Importer un fichier'),
              onPressed: () =>
                  context.ouvrir('${AppRoutes.etudiantsScolarite}/import'),
              icon: const Icon(Icons.upload_file_rounded)),
      ],
      boutonFlottant: gere && filieres.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => _ajouter(filieres),
              icon: const Icon(Icons.person_add_alt_rounded),
              label: Text(t('Inscrire')))
          : null,
      body: VueAsync(
        valeur: liste,
        reessayer: () =>
            ref.invalidate(dossiersEtabProvider(tous('inscriptions', _promo))),
        contenu: (l) => ListeDonnees<Fiche>(
          cle: 'etudiants',
          elements: l,
          entete: [
            if (etab?.quotaEtudiants != null && effectif != null) ...[
              Text(
                  t('{n} étudiants inscrits sur {total} prévus au contrat',
                      {'n': effectif, 'total': etab!.quotaEtudiants}),
                  style: TextStyle(
                      fontSize: 13, color: context.textSecondaryColor)),
              const SizedBox(height: 10),
            ],
            DropdownButtonFormField<String>(
              initialValue: _promo,
              isExpanded: true,
              decoration: InputDecoration(labelText: t('Promotion')),
              items: [
                DropdownMenuItem(value: '', child: Text(t('Toutes'))),
                for (final f in filieres)
                  for (final p in f.promos)
                    DropdownMenuItem(
                        value: p.id, child: Text('${p.filiere} ${p.niveau}')),
              ],
              onChanged: (v) => setState(() => _promo = v ?? ''),
            ),
            const SizedBox(height: 12),
            ...avisLimite(l.length),
          ],
          texte: (i) =>
              '${i.texte('prenom')} ${i.texte('nom')} ${i.id} ${i.texte('email')}',
          filtres: [
            Filtre(
                'statut',
                t('État'),
                [
                  for (final s in ['active', 'sortie']) (s, etatAffiche(s).$1),
                ],
                (i, v) => i.texte('statut') == v),
            Filtre(
                'compte',
                t('Compte'),
                [('oui', t('Ouvert')), ('non', t('Pas encore ouvert'))],
                (i, v) => i.texte('uid').isNotEmpty == (v == 'oui')),
          ],
          vide: EtatVide(
              icone: Icons.school_rounded,
              titre: t('Aucun étudiant inscrit'),
              message: t('Importez votre liste ou inscrivez un étudiant.')),
          ligne: (context, i) => LigneDonnee(
            icone: Icons.person_rounded,
            titre: '${i.texte('nom')} ${i.texte('prenom')}',
            detail: [
              i.id,
              i.texte('promoId').replaceAll('_', ' '),
              if (i.texte('groupe').isNotEmpty) i.texte('groupe'),
            ].join(' · '),
            etiquettes: [
              if (i.texte('statut') != 'active')
                EtiquetteEtat(i.texte('statut'))
              else if (i.texte('uid').isEmpty)
                Etiquette(t('Invité'), couleur: AppColors.warning),
            ],
            onTap: () =>
                context.ouvrir('${AppRoutes.etudiantsScolarite}/${i.id}'),
          ),
        ),
      ),
    );
  }
}

/// Erreur d'une ligne importée, dans la langue de l'application.
String messageImport(Fiche e) => switch (e.texte('cle')) {
      'promotion' => t('Cette promotion n\'existe pas dans l\'établissement.'),
      'doublon' => t('Email ou matricule en double dans le fichier'),
      'deja-inscrit' => t('Déjà inscrit dans l\'établissement'),
      _ => t('Une valeur manque ou n\'est pas valable'),
    };

/// Dossier d'un étudiant : inscription, parcours, documents.
class EtudiantScreen extends ConsumerWidget {
  final String matricule;
  const EtudiantScreen({super.key, required this.matricule});

  static String _nature(String n) => switch (n) {
        'redoublement' => t('Redoublement'),
        'transfert' => t('Transfert'),
        'reinscription' => t('Réinscription'),
        _ => t('Inscription'),
      };

  Future<void> _orienter(BuildContext context, Fiche i, List<Filiere> filieres,
          String annee) =>
      ouvrirFormulaire(
        context,
        titre: t('Réinscrire ou transférer'),
        message: t(
            'Les notes et résultats des années passées ne changent pas. La décision reste celle de votre règlement.'),
        champs: (v) => [
          ChampChoix('nature', t('Opération'),
              initiale: 'reinscription',
              options: [
                for (final n in ['reinscription', 'redoublement', 'transfert'])
                  (n, _nature(n)),
              ]),
          ...champsPromotion(filieres, v,
              filiere: i.texte('filiere'),
              niveau: i.texte('niveau'),
              groupe: i.texte('groupe')),
          ChampTexte('annee', t('Année universitaire'),
              initiale: annee, max: 9),
        ],
        bouton: t('Enregistrer'),
        action: 'etudiant.orienter',
        donnees: (v) => {'matricule': i.id, ...v},
        succes: t('Parcours mis à jour'),
      );

  Future<void> _sortir(BuildContext context, Fiche i) => ouvrirFormulaire(
        context,
        titre: t('Enregistrer un départ ?'),
        message: t(
            'Son accès se ferme et sa place se libère. Ses notes, résultats et documents sont conservés.'),
        champs: (_) => [ChampTexte('motif', t('Motif'), max: 300)],
        bouton: t('Enregistrer le départ'),
        danger: true,
        action: 'etudiant.sortir',
        donnees: (v) => {'matricule': i.id, 'motif': v['motif']},
        succes: t('Départ enregistré'),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final filieres = ref.watch(filieresProvider).valueOrNull ?? const [];
    final annee = ref.watch(anneeEnCoursProvider);
    return PageListe(
      titre: t('Dossier étudiant'),
      accueil: AppRoutes.etudiantsScolarite,
      body: VueAsync(
        valeur: ref.watch(dossierEtabProvider('inscriptions/$matricule')),
        contenu: (i) {
          if (i == null) {
            return EtatVide(
                icone: Icons.person_off_rounded,
                titre: t('Étudiant introuvable'));
          }
          final active = i.texte('statut') == 'active';
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              CarteInfos(
                titre: '${i.texte('prenom')} ${i.texte('nom')}',
                lignes: [
                  (t('Matricule'), i.id),
                  (t('État'), etatAffiche(i.texte('statut')).$1),
                  (t('Email'), i.texte('email')),
                  (t('Promotion'), i.texte('promoId').replaceAll('_', ' ')),
                  (t('Groupe'), i.texte('groupe')),
                  (t('Année'), i.texte('annee')),
                  (
                    t('Compte'),
                    i.texte('uid').isEmpty
                        ? t('Pas encore ouvert')
                        : t('Ouvert')
                  ),
                  (t('Motif du départ'), i.texte('sortieMotif')),
                ],
                actions: [
                  if (active && (user?.peut('etudiants.gerer') ?? false)) ...[
                    FilledButton(
                        onPressed: () => _orienter(context, i, filieres, annee),
                        child: Text(t('Réinscrire ou transférer'))),
                    OutlinedButton(
                        onPressed: () => _sortir(context, i),
                        child: Text(t('Enregistrer un départ'))),
                  ],
                  if (user?.peut('documents.emettre') ?? false)
                    OutlinedButton(
                        onPressed: () =>
                            emettreDocument(context, matricule: i.id),
                        child: Text(t('Émettre un document'))),
                ],
              ),
              const SizedBox(height: 20),
              TitreSection(t('Parcours')),
              const SizedBox(height: 10),
              for (final p in i.fiches('parcours').reversed) ...[
                LigneDonnee(
                  icone: Icons.timeline_rounded,
                  titre:
                      '${p.texte('annee')} · ${p.texte('promoId').replaceAll('_', ' ')}',
                  detail:
                      '${_nature(p.texte('motif'))} · ${jourDe(p.date('le'))}',
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Émet un document numéroté et vérifiable.
Future<Map<String, dynamic>?> emettreDocument(BuildContext context,
        {String matricule = ''}) =>
    ouvrirFormulaire(
      context,
      titre: t('Émettre un document'),
      message: t(
          'Il reçoit un numéro et un code de vérification. L\'étudiant le retrouve dans ses démarches.'),
      champs: (_) => [
        if (matricule.isEmpty)
          ChampTexte('matricule', t('Matricule'), max: 40, code: true),
        ChampChoix('type', t('Document'), initiale: 'certificat', options: [
          for (final x in ['certificat', 'attestation', 'carte'])
            (x, libelleDocument(x)),
        ]),
      ],
      bouton: t('Émettre'),
      action: 'document.emettre',
      donnees: (v) => {
        'type': v['type'],
        'matricule': matricule.isEmpty ? '${v['matricule']}'.trim() : matricule,
      },
      succes: t('Document émis'),
    );

/// Colonnes attendues et noms acceptés dans le fichier.
const _colonnes = <String, List<String>>{
  'prenom': ['prenom', 'prénom', 'first name', 'الاسم'],
  'nom': ['nom', 'last name', 'اللقب'],
  'email': ['email', 'e-mail', 'mail', 'courriel', 'البريد'],
  'matricule': ['matricule', 'id', 'numero', 'numéro', 'الرقم'],
  'filiere': ['filiere', 'filière', 'programme', 'program', 'الشعبة'],
  'niveau': ['niveau', 'level', 'المستوى'],
  'groupe': ['groupe', 'group', 'الفوج'],
};

/// Import d'un fichier CSV : aperçu, erreurs par ligne et quota avant tout.
class ImportEtudiantsScreen extends ConsumerStatefulWidget {
  const ImportEtudiantsScreen({super.key});

  @override
  ConsumerState<ImportEtudiantsScreen> createState() =>
      _ImportEtudiantsScreenState();
}

class _ImportEtudiantsScreenState extends ConsumerState<ImportEtudiantsScreen> {
  /// Le serveur traite 200 lignes par envoi.
  static const _paquet = 200;

  FichierChoisi? _fichier;
  List<Map<String, Object?>> _lignes = [];
  List<Fiche> _erreurs = [];
  int _valides = 0, _importes = 0, _effectif = 0;
  int? _quota;
  bool _envoi = false, _termine = false;
  String? _probleme;

  Future<void> _lire(FichierChoisi? f) async {
    setState(() {
      _fichier = f;
      _lignes = [];
      _erreurs = [];
      _valides = _importes = 0;
      _termine = false;
      _probleme = null;
    });
    if (f == null) return;
    final (titres, lignes) =
        lireCsv(utf8.decode(f.octets, allowMalformed: true));
    final index = {
      for (final c in _colonnes.entries)
        c.key: titres.indexWhere((x) => c.value.contains(x.trim())),
    };
    final manquantes = [
      for (final c in ['prenom', 'nom', 'email', 'filiere', 'niveau'])
        if (index[c]! < 0) c,
    ];
    if (manquantes.isNotEmpty) {
      setState(() => _probleme =
          t('Colonnes absentes : {liste}', {'liste': manquantes.join(', ')}));
      return;
    }
    String valeur(List<String> l, String c) {
      final i = index[c]!;
      return i >= 0 && i < l.length ? l[i] : '';
    }

    _lignes = [
      for (final (i, l) in lignes.indexed)
        {
          'ligne': i + 2,
          for (final c in _colonnes.keys) c: valeur(l, c),
        },
    ];
    await _envoyer(simulation: true);
  }

  Future<void> _envoyer({required bool simulation}) async {
    setState(() => _envoi = true);
    final erreurs = <Fiche>[];
    var valides = 0, importes = 0;
    try {
      for (var i = 0; i < _lignes.length; i += _paquet) {
        final r = Fiche.reponse(
            await appelerServeur(context, ref, 'etudiants.importer', {
          'lignes': _lignes.skip(i).take(_paquet).toList(),
          'simulation': simulation,
        }));
        if (!mounted) return;
        erreurs.addAll(r.fiches('erreurs'));
        valides += r.entier('valides');
        importes += r.entier('importes');
        if (i == 0) {
          _effectif = r.entier('effectif');
          _quota = r.entierOuNul('quota');
        }
      }
      setState(() {
        _valides = valides;
        _termine = !simulation;
      });
    } catch (e) {
      if (mounted) setState(() => _probleme = messageErreur(e));
    } finally {
      if (mounted) {
        setState(() {
          _erreurs = erreurs;
          _importes = importes;
          _envoi = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final depasse = _quota != null && _effectif + _valides > _quota!;
    return Scaffold(
      appBar: barreApp(t('Importer des étudiants'),
          accueil: AppRoutes.etudiantsScolarite),
      body: ListView(
        padding: margesPage(context, haut: 12),
        children: [
          Text(
              t('Fichier CSV avec ces colonnes : prénom, nom, email, filière, niveau. Matricule et groupe sont facultatifs.'),
              style: TextStyle(height: 1.45, color: context.textSecondaryColor)),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(t('Télécharger un modèle'),
                  style: TextStyle(color: context.textPrimaryColor)),
              BoutonExport(
                nom: 'modele_etudiants',
                colonnes: _colonnes.keys.toList(),
                lignes: () => [
                  [
                    'Prénom', 'Nom', 'etudiant@exemple.test', '', //
                    ref.read(filieresProvider).valueOrNull?.firstOrNull?.code ??
                        'INFO',
                    ref
                            .read(filieresProvider)
                            .valueOrNull
                            ?.firstOrNull
                            ?.niveaux
                            .firstOrNull ??
                        'L1',
                    'G1',
                  ],
                ],
              ),
            ]),
          ),
          const SizedBox(height: 12),
          SelecteurFichier(fichier: _fichier, actif: !_envoi, onChange: _lire),
          if (_envoi) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_probleme != null) ...[
            const SizedBox(height: 16),
            BandeauErreur(_probleme!),
          ],
          if (!_envoi && _lignes.isNotEmpty) ...[
            const SizedBox(height: 16),
            CarteInfos(
                titre: _termine ? t('Import terminé') : t('Aperçu'),
                lignes: [
                  (t('Lignes lues'), '${_lignes.length}'),
                  _termine
                      ? (t('Étudiants inscrits'), '$_importes')
                      : (t('Lignes prêtes'), '$_valides'),
                  (t('Lignes refusées'), '${_erreurs.length}'),
                  if (_quota != null)
                    (
                      t('Quota du contrat'),
                      t('{n} inscrits sur {total}', {
                        'n': _effectif + (_termine ? _importes : 0),
                        'total': _quota
                      })
                    ),
                ]),
            if (depasse && !_termine) ...[
              const SizedBox(height: 12),
              BandeauErreur(t(
                  'Cet import dépasse le quota de votre contrat. Réduisez la liste ou contactez UniTrack.')),
            ],
            if (!_termine && _valides > 0) ...[
              const SizedBox(height: 16),
              GradientButton(
                  label: tn(_valides, 'Inscrire {n} étudiant',
                      'Inscrire {n} étudiants'),
                  onPressed: () => _envoyer(simulation: false)),
            ],
            if (_erreurs.isNotEmpty) ...[
              const SizedBox(height: 20),
              TitreSection(t('Lignes à corriger')),
              const SizedBox(height: 10),
              for (final e in _erreurs.take(100)) ...[
                LigneDonnee(
                  icone: Icons.error_outline_rounded,
                  titre: t('Ligne {n}', {'n': e.entier('ligne')}),
                  detail: messageImport(e),
                ),
                const SizedBox(height: 8),
              ],
              if (_erreurs.length > 100)
                Text(t('Et {n} autres lignes.', {'n': _erreurs.length - 100}),
                    style: TextStyle(color: context.textSecondaryColor)),
            ],
          ],
        ],
      ),
    );
  }
}
