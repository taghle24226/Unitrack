import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/nombres.dart';
import '../../../core/widgets/depot_widgets.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/devoir_model.dart';
import '../../../models/rendu_model.dart';
import '../../auth/providers/session_provider.dart';
import '../../classes/historique_rendu.dart';
import '../../classes/qcm.dart';

class RenduScreen extends ConsumerStatefulWidget {
  /// Identifiant du devoir.
  final String id;
  const RenduScreen({super.key, required this.id});

  @override
  ConsumerState<RenduScreen> createState() => _RenduScreenState();
}

class _RenduScreenState extends ConsumerState<RenduScreen>
    with SoumissionMixin {
  final _reponseCtrl = TextEditingController();
  FichierChoisi? _fichier;
  bool _modification = false;

  Future<void> _soumettre(DevoirModel devoir, RenduModel? precedent) async {
    final texte = _reponseCtrl.text.trim();
    if (texte.isEmpty && _fichier == null && precedent?.fichier == null) {
      afficherMessage(context, t('Ajoutez une réponse ou un fichier.'),
          erreur: true);
      return;
    }
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;
    final repo = ref.read(repositoryProvider);
    // Relevée avant l'envoi du fichier, qui peut être long.
    final depose = ref.read(horlogeProvider)();
    var url = precedent?.fichier;
    final ok = await soumettre(
      avant: () async {
        if (_fichier == null) return;
        url = await repo.envoyerFichier(
          dossier: 'rendus',
          uid: user.uid,
          octets: _fichier!.octets,
          nom: _fichier!.nom,
        );
      },
      () => repo.soumettreRendu(
          RenduModel(
            id: '',
            devoirId: devoir.id,
            etudiantId: user.uid,
            fichier: url,
            texte: texte.isEmpty ? null : texte,
            statut: StatutRendu.rendu,
            deposeLocalAt: depose,
            enseignantId: devoir.enseignantId,
            matiereId: devoir.matiereId,
            etudiantNom: user.nomComplet,
            devoirTitre: devoir.titre,
          ),
          remplace: precedent),
      succes: t('Devoir rendu'),
    );
    if (ok && mounted) {
      setState(() {
        _modification = false;
        _fichier = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final devoirs = ref.watch(mesDevoirsProvider);
    final rendus = ref.watch(mesRendusProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(t('Devoir'), accueil: AppRoutes.devoirs, verre: true),
      body: VueAsync(
        valeur: combiner(
          [devoirs, rendus],
          () => (
            devoirs.requireValue.where((d) => d.id == widget.id).firstOrNull,
            rendus.requireValue
                .where((r) => r.devoirId == widget.id)
                .firstOrNull,
          ),
        ),
        reessayer: () {
          ref.invalidate(mesDevoirsProvider);
          ref.invalidate(mesRendusProvider);
        },
        contenu: (donnees) {
          final (devoir, rendu) = donnees;
          if (devoir == null) {
            return EtatVide(
              icone: Icons.search_off_rounded,
              titre: t('Devoir introuvable'),
              message: t('Il a peut-être été retiré par l\'enseignant.'),
            );
          }
          return ListView(
            padding: margesPage(context, sousBarre: true),
            children: [
              _Consigne(devoir),
              const SizedBox(height: 24),
              if (devoir.qcm)
                FeuilleQcm(devoir: devoir, rendu: rendu)
              else if (rendu != null && !_modification)
                ..._renduEnvoye(devoir, rendu)
              else
                ..._formulaire(devoir, rendu),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _renduEnvoye(DevoirModel devoir, RenduModel rendu) {
    final corrige = rendu.statut == StatutRendu.corrige;
    final aReprendre = rendu.statut == StatutRendu.aReprendre;
    return [
      TitreSection(corrige ? t('Correction') : t('Votre rendu'),
          action: corrige
              ? PastilleNote(rendu.note)
              : aReprendre
                  ? Etiquette(t('À reprendre'), couleur: AppColors.indigo)
                  : EtiquetteDepot(rendu, devoir.deadline)),
      const SizedBox(height: 12),
      if (aReprendre) ...[
        BandeauInfo(
            '${t('L\'enseignant attend une nouvelle version.')}\n${rendu.feedback ?? ''}',
            icone: Icons.replay_rounded),
        const SizedBox(height: 12),
      ],
      if (corrige && rendu.criteres.length == devoir.criteres.length)
        for (final (i, c) in devoir.criteres.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
                '${c.nom} : ${nombre(rendu.criteres[i])} / ${nombre(c.sur)}',
                style: TextStyle(color: context.textPrimaryColor)),
          ),
      if (corrige) ...[
        Carte(
          bordure: AppColors.success.withAlpha(80),
          child: TexteLibre(
            (rendu.feedback ?? '').isEmpty
                ? t('L\'enseignant n\'a pas laissé de commentaire.')
                : rendu.feedback!,
            style: TextStyle(
                fontSize: 14, height: 1.5, color: context.textPrimaryColor),
          ),
        ),
        const SizedBox(height: 20),
        TitreSection(t('Votre rendu')),
        const SizedBox(height: 12),
      ],
      SuiviDepot(rendu, devoir.deadline),
      if (rendu.texte != null) ...[
        const SizedBox(height: 10),
        Carte(
          child: TexteLibre(rendu.texte!,
              style: TextStyle(
                  fontSize: 14, height: 1.5, color: context.textPrimaryColor)),
        ),
      ],
      if (rendu.fichier != null) ...[
        const SizedBox(height: 10),
        LienFichier(rendu.fichier!),
      ],
      const SizedBox(height: 24),
      if (!corrige)
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _reponseCtrl.text = rendu.texte ?? '';
            _modification = true;
          }),
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: Text(aReprendre
              ? t('Déposer une nouvelle version')
              : t('Modifier mon rendu')),
        ),
      HistoriqueRendu(rendu.id),
    ];
  }

  List<Widget> _formulaire(DevoirModel devoir, RenduModel? precedent) => [
        if (devoir.deadline.isBefore(ref.read(horlogeProvider)())) ...[
          BandeauInfo(
            t('L\'échéance est passée. Votre rendu sera signalé en retard à '
                'l\'enseignant, sans pénalité automatique.'),
            icone: Icons.schedule_rounded,
            couleur: AppColors.danger,
          ),
          const SizedBox(height: 16),
        ],
        TitreSection(t('Votre réponse')),
        const SizedBox(height: 10),
        TextField(
          controller: _reponseCtrl,
          enabled: !envoi,
          minLines: 6,
          maxLines: 14,
          maxLength: 10000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
              hintText: t('Rédigez votre réponse ici…'), counterText: ''),
        ),
        const SizedBox(height: 12),
        if (precedent?.fichier != null && _fichier == null) ...[
          LienFichier(precedent!.fichier!),
          const SizedBox(height: 10),
        ],
        SelecteurFichier(
          fichier: _fichier,
          actif: !envoi,
          onChange: (f) => setState(() => _fichier = f),
        ),
        const SizedBox(height: 24),
        GradientButton(
          label: precedent == null
              ? t('Soumettre le devoir')
              : t('Remplacer mon rendu'),
          icone: Icons.send_rounded,
          chargement: envoi,
          onPressed: () => _soumettre(devoir, precedent),
        ),
        if (precedent != null)
          TextButton(
            onPressed:
                envoi ? null : () => setState(() => _modification = false),
            child: Text(t('Annuler')),
          ),
      ];

  @override
  void dispose() {
    _reponseCtrl.dispose();
    super.dispose();
  }
}

class _Consigne extends ConsumerWidget {
  final DevoirModel devoir;
  const _Consigne(this.devoir);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final couleur = couleurPour(devoir.matiereId);
    final matiere = (ref.watch(mesMatieresProvider).valueOrNull ?? const [])
        .where((m) => m.id == devoir.matiereId)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Carte(
          bordure: couleur.withAlpha(80),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Etiquette(devoir.typeNote.toUpperCase(), couleur: couleur),
                    Text(
                        t('Avant le {deadline}',
                            {'deadline': dateHeure(devoir.deadline)}),
                        style: TextStyle(
                            fontSize: 12, color: context.textSecondaryColor)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(devoir.titre,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: context.textPrimaryColor)),
                if (matiere != null)
                  Text(matiere.nom,
                      style: TextStyle(
                          fontSize: 13, color: context.textSecondaryColor)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        TitreSection(t('Consigne')),
        const SizedBox(height: 10),
        SelectableText(devoir.consigne,
            textDirection: TexteLibre.sens(devoir.consigne),
            style: TextStyle(
                fontSize: 14, height: 1.6, color: context.textPrimaryColor)),
        if (devoir.fichierConsigne != null) ...[
          const SizedBox(height: 12),
          LienFichier(devoir.fichierConsigne!),
        ],
      ],
    );
  }
}
