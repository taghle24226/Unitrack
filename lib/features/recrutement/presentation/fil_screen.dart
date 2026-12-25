import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/listes/fil_pagine.dart';
import '../../../core/widgets/identite.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../../../services/auth_service.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'affectation.dart';
import 'commun.dart';
import 'fil_actions.dart';
import 'fil_messages.dart';

/// Message écrit ici et pas encore confirmé par le serveur. [cle] ne change pas
/// d'un essai à l'autre : un renvoi ne crée pas de second message.
class _EnAttente {
  final String cle, texte;
  String? id, echec;
  _EnAttente(this.cle, this.texte);
}

/// Discussion privée d'un enseignant avec les recruteurs d'un établissement.
/// Elle n'ouvre l'accès à rien d'autre.
class FilScreen extends ConsumerStatefulWidget {
  final String id;
  const FilScreen({super.key, required this.id});

  @override
  ConsumerState<FilScreen> createState() => _FilScreenState();
}

class _FilScreenState extends ConsumerState<FilScreen> {
  final _ctrl = TextEditingController();
  final _attente = <_EnAttente>[];
  int _lu = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _ecrire() {
    final texte = _ctrl.text.trim();
    if (texte.isEmpty) return;
    _ctrl.clear();
    final m = _EnAttente(nouvelleCle(), texte);
    setState(() => _attente.insert(0, m));
    _envoyer(m);
  }

  Future<void> _envoyer(_EnAttente m) async {
    setState(() => m.echec = null);
    try {
      final r = await appelerServeur(context, ref, 'fil.envoyer',
          {'filId': widget.id, 'texte': m.texte, 'cle': m.cle});
      if (mounted) setState(() => m.id = '${r['id']}');
    } catch (e) {
      if (mounted) setState(() => m.echec = messageErreur(e));
    }
  }

  /// Marque lu ce qui est affiché. Sans réseau, ce sera à la prochaine visite.
  void _marquerLu(EtatFil etat) {
    final n = etat.elements.isEmpty ? 0 : etat.elements.last.entier('n');
    final deja = ref.read(lusProvider).valueOrNull?[widget.id] ?? 0;
    if (n <= _lu || n <= deja) return;
    _lu = n;
    appelerServeur(context, ref, 'fil.lu', {'filId': widget.id, 'n': n})
        .ignore();
  }

  @override
  Widget build(BuildContext context) {
    final cote = ref.watch(coteProvider);
    final valeur = ref.watch(filProvider(widget.id));
    ref.watch(lusProvider);
    ref.listen(etatMessagesProvider(widget.id), (_, e) {
      if (e.valueOrNull case final etat?) _marquerLu(etat);
    });
    final fil = valeur.valueOrNull;
    final detail = ref.watch(detailFilProvider(widget.id)).valueOrNull;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: barreApp(
        fil == null ? t('Discussion') : autrePartie(fil, cote),
        accueil: racineDe(cote),
        verre: true,
        actions: [
          if (fil != null) _MenuFil(fil: fil, detail: detail, cote: cote),
        ],
      ),
      body: VueAsync(
        valeur: valeur,
        reessayer: () => ref.invalidate(filProvider(widget.id)),
        contenu: (fil) => fil == null
            ? EtatVide(
                icone: Icons.lock_outline_rounded,
                titre: t('Discussion indisponible'),
                message:
                    t('Elle n\'existe plus, ou une autre personne la suit.'))
            : Column(children: [
                _Bandeau(fil: fil, detail: detail, cote: cote),
                Expanded(child: _messages(fil, detail, cote)),
                _pied(fil, detail, cote),
              ]),
      ),
    );
  }

  Widget _messages(Fiche fil, Fiche? detail, Cote cote) => VueAsync(
        valeur: ref.watch(etatMessagesProvider(widget.id)),
        reessayer: () => ref.invalidate(messagesFilProvider(widget.id)),
        contenu: (etat) {
          final recus = {for (final m in etat.elements) m.id};
          final attente = [
            for (final m in _attente)
              if (!recus.contains(m.id)) m,
          ];
          final liste = etat.elements.reversed.toList();
          final plus = etat.encore ? 1 : 0;
          return ListView.builder(
            reverse: true,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: attente.length + liste.length + plus,
            itemBuilder: (context, i) {
              if (i < attente.length) {
                final m = attente[i];
                return BulleAttente(
                    texte: m.texte,
                    echec: m.echec,
                    renvoyer: () => _envoyer(m),
                    retirer: () => setState(() => _attente.remove(m)));
              }
              final k = i - attente.length;
              if (k == liste.length) {
                return Center(
                  child: TextButton(
                      onPressed: etat.charge
                          ? null
                          : ref.read(messagesFilProvider(widget.id)).precedents,
                      child: Text(etat.charge
                          ? t('Chargement…')
                          : t('Messages précédents'))),
                );
              }
              return MessageFil(
                message: liste[k],
                precedent: k + 1 < liste.length ? liste[k + 1] : null,
                fil: fil,
                detail: detail,
                cote: cote,
              );
            },
          );
        },
      );

  Widget _pied(Fiche fil, Fiche? detail, Cote cote) {
    final statut = fil.texte('statut');
    if (statut == 'ouvert') {
      return _saisie(fil, detail, cote);
    }
    final Widget contenu;
    if (statut == 'demande' && !cote.recrute) {
      contenu = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
            t('Accepter ouvre la discussion. Vos coordonnées et vos CV restent privés.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
        const SizedBox(height: 10),
        Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              BoutonAction(
                  t('Accepter le contact'),
                  () => agir(context, ref, 'fil.accepter',
                      {'filId': fil.id, 'accepter': true}),
                  icone: Icons.check_rounded,
                  principal: true),
              BoutonAction(
                  t('Décliner'),
                  () => agir(context, ref, 'fil.accepter',
                      {'filId': fil.id, 'accepter': false}),
                  icone: Icons.close_rounded),
            ]),
      ]);
    } else {
      final parMoi = fil.texte('bloquePar') == cote.name;
      contenu = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
            switch (statut) {
              'demande' =>
                t('En attente de l\'accord de l\'enseignant. Vous pourrez écrire dès qu\'il aura accepté.'),
              'bloque' when parMoi => t('Vous avez bloqué ce contact.'),
              'refuse' => t('Demande de contact déclinée.'),
              _ => t('Cette discussion est terminée. Elle reste lisible.'),
            },
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
        if (statut == 'bloque' && parMoi)
          BoutonAction(
              t('Débloquer'), () => bloquerEchange(context, ref, fil, false)),
      ]);
    }
    return _Pied(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(width: double.infinity, child: contenu)),
    );
  }

  Widget _saisie(Fiche fil, Fiche? detail, Cote cote) {
    final fini = ['confirmee', 'refusee', 'retiree']
        .contains(detail?.texte('etat') ?? '');
    return _Pied(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          PopupMenuButton<VoidCallback>(
            tooltip: t('Joindre ou proposer'),
            enabled: detail != null,
            icon: Icon(Icons.add_circle_outline_rounded,
                color: context.textSecondaryColor),
            onSelected: (f) => f(),
            itemBuilder: (_) => [
              if (!cote.recrute)
                _choix(Icons.description_outlined, t('Envoyer un CV'),
                    () => partagerCv(context, ref, fil)),
              if (!fini)
                _choix(Icons.event_repeat_rounded, t('Proposer des horaires'),
                    () => proposerHoraires(context, ref, fil, detail!)),
              _choix(Icons.video_call_outlined, t('Proposer un entretien'),
                  () => proposerEntretien(context, ref, fil, detail!)),
            ],
          ),
          Expanded(
            child: TextField(
              controller: _ctrl,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: t('Écrire un message…'),
                counterText: '',
                fillColor: context.bgColor,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: t('Envoyer'),
            style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(46, 46)),
            icon: const Icon(Icons.send_rounded, size: 20),
            onPressed: _ecrire,
          ),
        ]),
      ),
    );
  }

  static PopupMenuItem<VoidCallback> _choix(
          IconData icone, String texte, VoidCallback faire) =>
      PopupMenuItem(
        value: faire,
        child: Row(children: [
          Icon(icone, size: 20),
          const SizedBox(width: 12),
          Flexible(child: Text(texte)),
        ]),
      );
}

class _Pied extends StatelessWidget {
  final Widget child;
  const _Pied({required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          border: Border(top: BorderSide(color: context.borderColor)),
        ),
        child: SafeArea(top: false, child: child),
      );
}

/// Sujet de l'échange et étape en cours.
class _Bandeau extends StatelessWidget {
  final Fiche fil;
  final Fiche? detail;
  final Cote cote;
  const _Bandeau({required this.fil, this.detail, required this.cote});

  @override
  Widget build(BuildContext context) {
    final etat = detail?.texte('etat') ?? '';
    final offre = detail?.sous('offre').texte('statut') ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
          color: context.surfaceColor,
          border: Border(bottom: BorderSide(color: context.borderColor))),
      child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
                fil.texte('titre').isEmpty
                    ? t('Disponibilité')
                    : fil.texte('titre'),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.textPrimaryColor)),
            if (etat.isNotEmpty)
              Etiquette(libelleEtatCandidature(etat),
                  couleur: couleurStatut(etat)),
            if (offre.isNotEmpty && offre != 'publiee')
              Etiquette(
                  t('Offre : {etat}',
                      {'etat': libelleStatutOffre(offre).toLowerCase()}),
                  couleur: AppColors.textHint),
          ]),
    );
  }
}

class _MenuFil extends ConsumerWidget {
  final Fiche fil;
  final Fiche? detail;
  final Cote cote;
  const _MenuFil({required this.fil, this.detail, required this.cote});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recrute = cote.recrute, etat = detail?.texte('etat') ?? '';
    final d = detail;
    final fini = ['confirmee', 'refusee', 'retiree'].contains(etat);
    final offre = fil.texte('offreId');
    final voitOffre = !recrute || peutIci(ref, 'recrutement.publier');
    final affecte = recrute && peutIci(ref, 'recrutement.affecter');
    final bloque = fil.texte('bloquePar');
    PopupMenuItem<VoidCallback> choix(String texte, VoidCallback faire) =>
        PopupMenuItem(value: faire, child: Text(texte));
    return PopupMenuButton<VoidCallback>(
      tooltip: t('Actions'),
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (f) => f(),
      itemBuilder: (_) => [
        if (offre.isNotEmpty && voitOffre)
          choix(t('Voir l\'offre'),
              () => context.ouvrir('${racineDe(cote)}/offres/$offre')),
        if (recrute && d != null)
          choix(t('Compte rendu interne'),
              () => noteInterne(context, ref, fil, d)),
        if (affecte)
          choix(
              t('Recruteurs'),
              () => affecterRecruteurs(context, ref,
                  filId: fil.id, actuels: fil.textes('recruteurs'))),
        if (recrute &&
            d != null &&
            (d.oui('favoriPossible') || d.oui('favori')))
          choix(
              d.oui('favori')
                  ? t('Retirer des favoris')
                  : t('Garder en favori'), () async {
            await agir(
                context,
                ref,
                'fil.favori',
                {'filId': fil.id, 'actif': !d.oui('favori')},
                d.oui('favori')
                    ? t('Retiré des favoris')
                    : t('Ajouté aux favoris'));
            ref.invalidate(detailFilProvider(fil.id));
          }),
        if (d != null && !fini && fil.texte('statut') == 'ouvert')
          choix(recrute ? t('Ne pas retenir') : t('Retirer ma candidature'),
              () => cloreEchange(context, ref, fil, cote)),
        if (bloque.isEmpty)
          choix(t('Bloquer ce contact'),
              () => bloquerEchange(context, ref, fil, true)),
        choix(t('Signaler'), () => signalerEchange(context, fil)),
      ],
    );
  }
}
