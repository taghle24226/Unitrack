import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/fiche.dart';
import '../application/recrutement_providers.dart';
import '../domain/reseau.dart';
import 'commun.dart';
import 'fil_actions.dart';

// Contenu d'une discussion : textes, étapes, CV, horaires et entretiens.

class MessageFil extends StatelessWidget {
  final Fiche message, fil;
  final Fiche? precedent, detail;
  final Cote cote;
  const MessageFil(
      {super.key,
      required this.message,
      required this.fil,
      required this.cote,
      this.precedent,
      this.detail});

  @override
  Widget build(BuildContext context) {
    final m = message;
    final moi = m.texte('cote') == cote.name;
    final le = m.date('le');
    if (m.texte('type') == 'systeme') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
            [
              texteEvenement(m.texte('detail.evenement')),
              if (m.texte('texte').isNotEmpty) '« ${m.texte('texte')} »',
              if (le != null) heureMessage(le),
            ].join(' · '),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
      );
    }
    final nouveau = precedent == null ||
        precedent!.texte('de') != m.texte('de') ||
        precedent!.texte('type') == 'systeme';
    final vu = moi &&
        fil.entier('messages') == m.entier('n') &&
        fil.entier('vu.${cote.autre.name}') >= m.entier('n');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment:
            moi ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!moi && nouveau)
            Padding(
              padding: const EdgeInsets.only(bottom: 3, top: 4),
              child: Text(m.texte('nom'),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondaryColor)),
            ),
          switch (m.texte('type')) {
            'cv' => _CarteCv(message: m, detail: detail, cote: cote),
            'proposition' => _CarteProposition(
                message: m, fil: fil, detail: detail, cote: cote),
            'entretien' =>
              _CarteEntretien(message: m, fil: fil, detail: detail, cote: cote),
            _ => BulleTexte(m.texte('texte'), moi: moi),
          },
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
                [
                  if (le != null) heureMessage(le),
                  if (vu) t('Vu'),
                ].join(' · '),
                style: TextStyle(fontSize: 11, color: context.textHintColor)),
          ),
        ],
      ),
    );
  }
}

class BulleTexte extends StatelessWidget {
  final String texte;
  final bool moi;
  const BulleTexte(this.texte, {super.key, required this.moi});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 480),
        margin:
            EdgeInsetsDirectional.only(start: moi ? 48 : 0, end: moi ? 0 : 32),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: moi ? context.accentDegrade : null,
          color: moi ? null : context.surfaceColor,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(18),
            topEnd: const Radius.circular(18),
            bottomStart: Radius.circular(moi ? 18 : 4),
            bottomEnd: Radius.circular(moi ? 4 : 18),
          ),
          border: moi ? null : Border.all(color: context.borderColor),
        ),
        child: TexteLibre(texte,
            style: TextStyle(
                fontSize: 15,
                color: moi ? Colors.white : context.textPrimaryColor)),
      );
}

/// Message pas encore confirmé par le serveur, ou refusé.
class BulleAttente extends StatelessWidget {
  final String texte;
  final String? echec;
  final VoidCallback renvoyer, retirer;
  const BulleAttente(
      {super.key,
      required this.texte,
      required this.echec,
      required this.renvoyer,
      required this.retirer});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Opacity(opacity: 0.7, child: BulleTexte(texte, moi: true)),
          const SizedBox(height: 3),
          if (echec == null)
            Text(t('Envoi…'),
                style: TextStyle(fontSize: 11, color: context.textHintColor))
          else ...[
            Text(t('Non envoyé. {raison}', {'raison': echec}),
                textAlign: TextAlign.end,
                style: TextStyle(
                    fontSize: 12, color: context.encre(AppColors.danger))),
            Wrap(children: [
              TextButton(onPressed: retirer, child: Text(t('Effacer'))),
              TextButton(onPressed: renvoyer, child: Text(t('Réessayer'))),
            ]),
          ],
        ]),
      );
}

/// Carte opaque d'une pièce de l'échange.
class _Piece extends StatelessWidget {
  final IconData icone;
  final String titre, note;
  final Etiquette? etat;
  final List<Widget> contenu;
  const _Piece(
      {required this.icone,
      required this.titre,
      required this.contenu,
      this.note = '',
      this.etat});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Carte(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icone, size: 20, color: context.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(titre,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimaryColor)),
              ),
              if (etat != null) etat!,
            ]),
            const SizedBox(height: 8),
            if (note.isNotEmpty) ...[
              TexteLibre(note),
              const SizedBox(height: 8),
            ],
            ...contenu,
          ]),
        ),
      );
}

TextStyle _corps(BuildContext context) =>
    TextStyle(fontSize: 14, height: 1.5, color: context.textPrimaryColor);
TextStyle _petit(BuildContext context) =>
    TextStyle(fontSize: 12, color: context.textSecondaryColor);

class _CarteCv extends ConsumerWidget {
  final Fiche message;
  final Fiche? detail;
  final Cote cote;
  const _CarteCv({required this.message, this.detail, required this.cote});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = message.texte('cible');
    final lisible = !cote.recrute || detail?.oui('peutLireCv') == true;
    final p = lisible ? ref.watch(partageProvider(id)).valueOrNull : null;
    final actif = p?.texte('statut') == 'actif';
    return _Piece(
      icone: Icons.description_outlined,
      titre: message.texte('texte'),
      etat: p == null || actif
          ? null
          : Etiquette(t('Accès retiré'), couleur: AppColors.textHint),
      contenu: [
        if (!lisible)
          Text(
              detail == null
                  ? t('Chargement…')
                  : t('Votre rôle ne permet pas d\'ouvrir les CV.'),
              style: _petit(context))
        else if (actif)
          Wrap(spacing: 8, runSpacing: 8, children: [
            BoutonAction(
                t('Ouvrir le CV'), () => ouvrirCv(context, ref, partageId: id),
                icone: Icons.open_in_new_rounded),
            if (!cote.recrute)
              BoutonAction(
                  t('Retirer l\'accès'),
                  () => agir(context, ref, 'cv.revoquer', {'id': id},
                      t('Accès retiré. Les prochaines ouvertures seront refusées.')),
                  icone: Icons.lock_outline_rounded),
          ])
        else if (p != null)
          Text(t('Ce CV ne peut plus être ouvert.'), style: _petit(context)),
      ],
    );
  }
}

class _CarteProposition extends ConsumerWidget {
  final Fiche message, fil;
  final Fiche? detail;
  final Cote cote;
  const _CarteProposition(
      {required this.message,
      required this.fil,
      this.detail,
      required this.cote});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref
        .watch(filProvider('${fil.id}/propositions/${message.texte('cible')}'))
        .valueOrNull;
    if (p == null) return const _PieceChargement();
    final statut = p.texte('statut');
    final aMoi = p.texte('par') == cote.name;
    return _Piece(
      icone: Icons.event_repeat_rounded,
      titre: t('Proposition d\'horaires'),
      note: message.texte('texte'),
      etat: switch (statut) {
        'confirmee' => Etiquette(t('Confirmée'), couleur: AppColors.success),
        'refusee' => Etiquette(t('Déclinée'), couleur: AppColors.danger),
        'remplacee' => Etiquette(t('Remplacée'), couleur: AppColors.textHint),
        _ => null,
      },
      contenu: [
        Text(
            [
              if (p.texte('matiere').isNotEmpty) p.texte('matiere'),
              textePeriode(p.texte('du'), p.texte('au')),
              for (final x in p.fiches('plages')) textePlage(x.donnees),
              if (p.textes('exceptions').isNotEmpty)
                t('Sauf {dates}', {
                  'dates': [
                    for (final d in p.textes('exceptions'))
                      jourMois(DateTime.parse(d)),
                  ].join(', ')
                }),
              [libelleModalite(p.texte('modalite')), p.texte('lieu')]
                  .where((x) => x.isNotEmpty)
                  .join(' · '),
            ].join('\n'),
            style: _corps(context)),
        Text(heureDe(p.texte('fuseau')), style: _petit(context)),
        if (statut == 'active' && fil.texte('statut') == 'ouvert') ...[
          const SizedBox(height: 10),
          if (aMoi)
            Text(t('En attente de l\'accord de l\'autre personne.'),
                style: _petit(context))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              BoutonAction(t('Accepter'),
                  () => accepterProposition(context, ref, fil, p, cote),
                  icone: Icons.check_rounded, principal: true),
              if (detail != null)
                BoutonAction(t('Autre horaire'),
                    () => proposerHoraires(context, ref, fil, detail!, base: p),
                    icone: Icons.edit_calendar_rounded),
              BoutonAction(
                  t('Décliner'),
                  () => agir(context, ref, 'fil.confirmer', {
                        'filId': fil.id,
                        'propositionId': p.id,
                        'accepter': false,
                      }),
                  icone: Icons.close_rounded),
            ]),
        ],
        if (statut == 'confirmee') ...[
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
                onPressed: () => context.ouvrir(routeMission(cote, p.id)),
                icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
                label: Text(t('Voir la mission'))),
          ),
        ],
      ],
    );
  }
}

class _CarteEntretien extends ConsumerWidget {
  final Fiche message, fil;
  final Fiche? detail;
  final Cote cote;
  const _CarteEntretien(
      {required this.message,
      required this.fil,
      this.detail,
      required this.cote});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eid = message.texte('cible');
    final e = ref.watch(filProvider('${fil.id}/entretiens/$eid')).valueOrNull;
    if (e == null) return const _PieceChargement();
    final fuseau = detail?.texte('fuseau') ?? '';
    String moment(Fiche c) {
      final d = c.date('debut');
      return d == null
          ? ''
          : '${seanceDatee(tz.TZDateTime.from(d, lieuDe(fuseau)))} · '
              '${t('{n} min', {'n': c.entier('minutes')})}';
    }

    Future<void> repondre(Map<String, Object?> donnees) => agir(
        context,
        ref,
        'fil.entretien.repondre',
        {'filId': fil.id, 'entretienId': eid, ...donnees});
    final maintenant = ref.watch(horlogeProvider)();
    final statut = e.texte('statut'), lien = e.texte('lien');
    final choix = e.fiches('creneaux');
    final aMoi = e.texte('par') == cote.name;
    final ouvert = fil.texte('statut') == 'ouvert';
    return _Piece(
      icone: Icons.video_call_outlined,
      titre: t('Entretien'),
      note: message.texte('texte'),
      etat: switch (statut) {
        'accepte' => Etiquette(t('Confirmé'), couleur: AppColors.success),
        'annule' => Etiquette(t('Annulé'), couleur: AppColors.danger),
        'remplace' => Etiquette(t('Remplacé'), couleur: AppColors.textHint),
        _ => null,
      },
      contenu: [
        if (statut == 'accepte')
          Text(moment(e.sous('choisi')), style: _corps(context))
        else if (statut == 'propose' && !aMoi && ouvert)
          for (final (i, c) in choix.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: (c.date('debut')?.isAfter(maintenant) ?? false)
                  ? BoutonAction(moment(c), () => repondre({'choix': i}),
                      icone: Icons.check_rounded)
                  : Text(t('{moment} (passé)', {'moment': moment(c)}),
                      style: _petit(context)),
            )
        else
          Text(choix.map(moment).join('\n'), style: _corps(context)),
        if (fuseau.isNotEmpty) Text(heureDe(fuseau), style: _petit(context)),
        if (e.texte('lieu').isNotEmpty)
          Text(e.texte('lieu'), style: _corps(context)),
        if (ouvert && ['propose', 'accepte'].contains(statut)) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (lien.isNotEmpty)
              OutlinedButton.icon(
                  onPressed: () =>
                      ouvrirLien(context, () async => Uri.parse(lien)),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(t('Ouvrir le lien'))),
            if (detail != null && statut == 'propose' && !aMoi)
              BoutonAction(t('Autre créneau'),
                  () => proposerEntretien(context, ref, fil, detail!),
                  icone: Icons.edit_calendar_rounded),
            BoutonAction(
                t('Annuler l\'entretien'), () => repondre({'annuler': true}),
                icone: Icons.close_rounded),
          ]),
        ],
      ],
    );
  }
}

class _PieceChargement extends StatelessWidget {
  const _PieceChargement();

  @override
  Widget build(BuildContext context) => _Piece(
      icone: Icons.hourglass_empty_rounded,
      titre: t('Chargement…'),
      contenu: const []);
}

/// Heure d'un message, avec le jour s'il n'est pas d'aujourd'hui.
String heureMessage(DateTime d) =>
    '${dateMessage(d)}${joursEntre(aLHeureLocale(d), aLHeureLocale(DateTime.now())) == 0 ? '' : ' ${heure(d)}'}';
