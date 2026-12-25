import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/auth_service.dart';
import '../../services/ics_service.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import 'ui.dart';

/// Propose un fichier d'agenda à enregistrer ou à envoyer.
Future<void> partagerIcs(BuildContext context, String contenu) async {
  // Sur iPad, la feuille de partage s'ancre au bouton.
  final boite = context.findRenderObject() as RenderBox?;
  try {
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(utf8.encode(contenu),
            name: 'unitrack.ics', mimeType: 'text/calendar'),
      ],
      fileNameOverrides: const ['unitrack.ics'],
      subject: t('Agenda UniTrack'),
      sharePositionOrigin:
          boite == null ? null : boite.localToGlobal(Offset.zero) & boite.size,
    ));
  } catch (e) {
    if (context.mounted) {
      afficherMessage(context, messageErreur(e), erreur: true);
    }
  }
}

/// Exporte l'agenda (séances, et échéances pour l'étudiant) en fichier ICS.
class BoutonExportCalendrier extends ConsumerWidget {
  final bool enseignant;
  const BoutonExportCalendrier.etudiant({super.key}) : enseignant = false;
  const BoutonExportCalendrier.enseignant({super.key}) : enseignant = true;

  String? _contenu(WidgetRef ref) {
    final maintenant = ref.read(horlogeProvider)();
    final calendrier = ref.read(calendrierProvider);
    final etablissement = ref.read(institutionIdProvider);
    if (enseignant) {
      final edts = ref.read(tousLesEdtProvider).valueOrNull;
      final matieres = ref.read(matieresEnseignantProvider).valueOrNull;
      if (edts == null || matieres == null) return null;
      return IcsService.generer(
        maintenant: maintenant,
        calendrier: calendrier,
        etablissement: etablissement,
        edts: {for (final e in edts) e.id: e},
        matieres: {for (final m in matieres) m.id},
      );
    }
    final edt = ref.read(monEdtProvider);
    final devoirs = ref.read(mesDevoirsProvider).valueOrNull;
    if (!edt.hasValue || devoirs == null) return null;
    return IcsService.generer(
      maintenant: maintenant,
      calendrier: calendrier,
      etablissement: etablissement,
      edts: {if (edt.value case final e?) e.id: e},
      devoirs: devoirs,
      nomsMatieres: {
        for (final m in ref.read(mesMatieresProvider).valueOrNull ?? const [])
          m.id: m.nom,
      },
    );
  }

  Future<void> _exporter(BuildContext context, WidgetRef ref) async {
    final contenu = _contenu(ref);
    if (contenu == null) {
      afficherMessage(context, t('Agenda en cours de chargement. Réessayez.'),
          erreur: true);
      return;
    }
    await partagerIcs(context, contenu);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(calendrierProvider);
    // Garde les données chargées tant que le bouton est visible.
    if (enseignant) {
      ref.watch(tousLesEdtProvider);
      ref.watch(matieresEnseignantProvider);
    } else {
      ref.watch(monEdtProvider);
      ref.watch(mesDevoirsProvider);
      ref.watch(mesMatieresProvider);
    }
    return IconButton(
      tooltip: t('Exporter vers mon calendrier'),
      icon: const Icon(Icons.ios_share_rounded),
      onPressed: () => _exporter(context, ref),
    );
  }
}
