// Les deux sens d'UniTrack Connect, joués par deux personnes fictives contre
// les émulateurs locaux. Voir docs/RECRUTEMENT.md.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uni_track/core/constants/app_routes.dart';
import 'package:uni_track/core/providers/donnees_providers.dart';
import 'package:uni_track/core/providers/firebase_providers.dart';
import 'package:uni_track/core/widgets/liste_donnees.dart';
import 'package:uni_track/services/backend.dart';

import 'outils.dart';

const _reseau = 'reseau/v1';

/// PDF fictif : le parcours n'utilise aucun fichier de l'appareil.
final _cv = base64Encode(latin1.encode('%PDF-1.4\n'
    '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
    '2 0 obj<</Type/Pages/Count 1/Kids[3 0 R]>>endobj\n'
    '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 300 200]>>endobj\n'
    'trailer<</Root 1 0 R>>\n%%EOF'));

void main() {
  initialiser();

  /// Prochain jour de cours possible, comme on l'écrit dans le calendrier.
  final debut = DateTime.now().add(const Duration(days: 7));
  final fin = debut.add(const Duration(days: 62));
  String saisie(DateTime d) =>
      '${'${d.day}'.padLeft(2, '0')}/${'${d.month}'.padLeft(2, '0')}/${d.year}';

  Future<void> dater(WidgetTester t, String label, DateTime d) async {
    await toucher(
        t,
        find.ancestor(
            of: find.text(label), matching: find.byType(InputDecorator)));
    await attendre(t, find.byType(DatePickerDialog));
    await toucher(
        t,
        find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byIcon(Icons.edit_outlined)));
    await t.enterText(
        find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextField)),
        saisie(d));
    await patienter(t, 3);
    await toucher(
        t,
        find.descendant(
            of: find.byType(DatePickerDialog), matching: find.text('OK')));
  }

  Future<void> heure(WidgetTester t, String label, String h) async {
    await toucher(
        t,
        find.ancestor(
            of: find.text(label).last, matching: find.byType(InputDecorator)));
    // La liste des heures est longue et ne construit que ce qui se voit.
    final cible = find.text(h).hitTestable();
    for (var i = 0; i < 30 && cible.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, -160));
      await patienter(t, 2);
    }
    await patienter(t, 3);
    await t.tap(find.text(h).hitTestable().last);
    await patienter(t, 5);
  }

  Future<void> creneauMardi(WidgetTester t, String de, String a) async {
    await toucher(t, find.byTooltip('Mardi'));
    await heure(t, 'Fin', a);
    await heure(t, 'Début', de);
    await toucher(t, find.text('Ajouter ce créneau'));
    await attendre(t, find.text('Mardi, $de – $a'));
  }

  Future<void> discipline(WidgetTester t) async {
    await t.ensureVisible(find.byIcon(Icons.search_rounded).last);
    await t.enterText(
        find.widgetWithText(TextField, 'Chercher une discipline'), 'routage');
    await patienter(t, 4);
    await toucher(t, find.widgetWithText(ActionChip, 'Réseaux et routage'));
  }

  Future<void> menu(WidgetTester t, String bouton, String choix) async {
    await toucher(t, find.byTooltip(bouton));
    await toucher(t, find.text(choix).last);
  }

  /// Un avis ouvert depuis la liste mène au bon écran, dans le bon espace.
  Future<void> suivreAlerte(WidgetTester t, String titre) async {
    await ouvrir(t, AppRoutes.notifications);
    await toucher(t, find.text(titre));
    await patienter(t, 10);
  }

  Backend serveur(WidgetTester t) => conteneur(t).read(backendProvider);

  Future<String?> refusPour(Future<Object?> Function() f) async {
    try {
      await f();
      return null;
    } on RefusBackend catch (e) {
      return e.cle;
    }
  }

  testWidgets('proposer, répondre, échanger, réserver', (t) async {
    await demarrer(t);

    // ─── 1. L'enseignante ouvre son espace et propose le mardi de 14 à 18 h ───
    await connecter(t, 'enseignant', AppRoutes.etablissements);
    await entrer(t, 'Université Fictive A', 'Espace enseignant',
        AppRoutes.dashboardEnseignant);
    await capture(t, '50_enseignant_accueil');
    await toucher(t, find.text('Opportunités'));
    await capture(t, '51_opportunites_bienvenue');
    await toucher(t, find.text('Commencer'));
    await attendre(t, find.text('Proposer mes disponibilités'));

    await menu(t, 'Mon espace', 'Profil et alertes');
    await toucher(t, find.text('Modifier'));
    await toucher(t, find.text('Recevoir les offres de mes disciplines'));
    await discipline(t);
    await saisir(t, 'Ville (facultatif)', 'Nouakchott');
    FocusManager.instance.primaryFocus?.unfocus();
    await toucher(t, find.text('Enregistrer'));
    await attendre(t, find.text('Dès la publication'));
    await patienter(t, 30);
    await capture(t, '52_opportunites_profil');
    await t.binding.handlePopRoute();
    await patienter(t);

    await toucher(t, find.text('Proposer mes disponibilités').first);
    await dater(t, 'À partir du', debut);
    await dater(t, 'Jusqu\'au', fin);
    await creneauMardi(t, '14:00', '18:00');
    await capture(t, '53_disponibilite_saisie');
    await toucher(t, find.text('Continuer'));
    await attendre(t, find.textContaining('1 établissement sera prévenu'));
    expect(find.textContaining('Université Fictive E'), findsWidgets);
    await capture(t, '54_disponibilite_destinataires');
    await toucher(t, find.widgetWithText(FilledButton, 'Publier').last);
    await attendre(t, find.text('Publiée'));
    await capture(t, '55_disponibilite_publiee');
    final uid = conteneur(t).read(firebaseAuthProvider).currentUser!.uid;
    await serveur(t).appeler(
        'cv.deposer', {'nom': 'CV fictif', 'base64': _cv, 'cle': 'parcours'});
    await revenir(t, AppRoutes.dashboardEnseignant);
    await deconnecter(t);

    // ─── 2. L'établissement E est alerté, puis publie une offre 15-17 h ───
    await connecter(t, 'recruteur', AppRoutes.dashboardScolarite);
    await capture(t, '60_recruteur_accueil');
    await suivreAlerte(t, 'Enseignant disponible');
    await attendre(t, find.text('Mardi, 14:00 – 18:00'));
    expect(find.text('Contacter'), findsOneWidget);
    expect(find.textContaining('Université Fictive A'), findsNothing);
    await capture(t, '61_enseignant_disponible');
    await revenir(t, AppRoutes.dashboardScolarite);

    await ouvrir(t, '${AppRoutes.recrutement}?vue=offres');
    await toucher(t, find.text('Rechercher un enseignant').first);
    await saisir(t, 'Matière', 'Routage');
    await discipline(t);
    await dater(t, 'À partir du', debut);
    await dater(t, 'Jusqu\'au', fin);
    await creneauMardi(t, '15:00', '17:00');
    await dater(
        t, 'Réponse avant le', DateTime.now().add(const Duration(days: 5)));
    await toucher(t, find.text('Continuer'));
    await attendre(t, find.text('Brouillon'));
    await toucher(t, find.widgetWithText(FilledButton, 'Publier').first);
    // Une seule personne, bien qu'elle enseigne dans A et dans B.
    await attendre(t, find.textContaining('1 enseignant abonné'));
    await capture(t, '62_offre_confirmation');
    await toucher(t, find.widgetWithText(FilledButton, 'Publier').last);
    await attendre(t, find.text('Publiée'));
    await capture(t, '63_offre_publiee');
    await revenir(t, AppRoutes.dashboardScolarite);
    await deconnecter(t);

    // ─── 3. Alerte unique, motif de correspondance, candidature et CV ───
    await connecter(t, 'enseignant', AppRoutes.etablissements);
    await entrer(t, 'Université Fictive B', 'Espace enseignant',
        AppRoutes.dashboardEnseignant);
    await ouvrir(t, AppRoutes.notifications);
    await attendre(t, find.text('Nouvelle offre de vacation'));
    expect(find.text('Nouvelle offre de vacation'), findsOneWidget);
    await capture(t, '64_alerte_enseignant');
    await toucher(t, find.text('Nouvelle offre de vacation'));
    await attendre(t, find.text('Ce qui vous correspond'));
    expect(find.textContaining('Mardi, 15:00 – 17:00'), findsWidgets);
    await capture(t, '65_offre_correspondance');
    await toucher(t, find.text('Proposer ma candidature'));
    await toucher(t, find.text('Envoyer ma candidature'));
    await attendre(t, find.byTooltip('Joindre ou proposer'));
    await menu(t, 'Joindre ou proposer', 'Envoyer un CV');
    await capture(t, '66_cv_accord');
    await toucher(t, find.byType(Switch).last);
    await toucher(t, find.text('Envoyer le CV'));
    await attendre(t, find.text('Retirer l\'accès'));
    await capture(t, '67_fil_enseignant');
    await revenir(t, AppRoutes.dashboardEnseignant);
    await deconnecter(t);

    // ─── 4. La recruteuse ouvre le CV et propose 16-18 h ───
    await connecter(t, 'recruteur', AppRoutes.dashboardScolarite);
    await suivreAlerte(t, 'Nouvelle candidature');
    await attendre(t, find.text('Ouvrir le CV'));
    final partage = (await db
            .collection('$_reseau/partages')
            .where('institutionId',
                isEqualTo: conteneur(t).read(institutionIdProvider))
            .get())
        .docs
        .single;
    final institution = partage['institutionId'] as String;
    Future<Object?> lienCv() => serveur(t).appeler(
        'cv.ouvrir', {'partageId': partage.id, 'institutionId': institution});
    expect(await refusPour(lienCv), isNull);
    await menu(t, 'Joindre ou proposer', 'Proposer des horaires');
    await toucher(t, find.byTooltip('Retirer').first);
    await creneauMardi(t, '16:00', '18:00');
    await capture(t, '68_proposition_saisie');
    await toucher(t, find.text('Envoyer la proposition'));
    await attendre(t, find.textContaining('En attente de l\'accord'));
    await capture(t, '69_fil_recruteur');
    await revenir(t, AppRoutes.dashboardScolarite);
    await deconnecter(t);

    // ─── 5. Accord de l'enseignante : le créneau est réservé, le reste proposé ───
    await connecter(t, 'enseignant', AppRoutes.etablissements);
    await entrer(t, 'Université Fictive A', 'Espace enseignant',
        AppRoutes.dashboardEnseignant);
    await suivreAlerte(t, 'Proposition d\'horaires');
    await toucher(t, find.text('Accepter'));
    await capture(t, '70_confirmation');
    await toucher(t, find.text('Confirmer la mission'));
    await attendre(t, find.text('Mission confirmée'));
    await patienter(t, 10);
    await capture(t, '71_mission_enseignant');
    final dispo = (await db
            .collection('$_reseau/disponibilites')
            .where('uid', isEqualTo: uid)
            .get())
        .docs
        .single;
    // La fiche de l'établissement ne propose plus que 14-16 h.
    await revenir(t, AppRoutes.dashboardEnseignant);
    await ouvrir(t, '${AppRoutes.opportunites}/agenda');
    await capture(t, '72_agenda_prive');
    await revenir(t, AppRoutes.dashboardEnseignant);
    await ouvrir(t, '${AppRoutes.opportunites}/cv');
    await toucher(
        t,
        find.descendant(
            of: find.widgetWithText(LigneDonnee, 'Université Fictive E'),
            matching: find.byTooltip('Actions')));
    await toucher(t, find.text('Retirer l\'accès').last);
    await patienter(t, 20);
    await capture(t, '73_cv_retire');
    await revenir(t, AppRoutes.dashboardEnseignant);
    await deconnecter(t);

    // ─── 6. CV retiré, créneau restant et mission chez E ───
    await connecter(t, 'recruteur', AppRoutes.dashboardScolarite);
    expect(await refusPour(lienCv), isNotNull);
    await ouvrir(t, '${AppRoutes.recrutement}/enseignants/${dispo.id}');
    await attendre(t, find.text('Mardi, 14:00 – 16:00'));
    expect(find.text('Mardi, 14:00 – 18:00'), findsNothing);
    await capture(t, '74_creneau_restant');
    await revenir(t, AppRoutes.dashboardScolarite);
    await visiter(t, '75_recrutement', {
      'bord': AppRoutes.recrutement,
      'heures': '${AppRoutes.recrutement}/heures',
    });
    await deconnecter(t);

    // ─── 7. Un autre domaine n'a reçu aucune alerte et ne voit pas le fil ───
    await connecter(t, 'enseignant2', AppRoutes.dashboardEnseignant);
    await ouvrir(t, AppRoutes.notifications);
    expect(find.text('Nouvelle offre de vacation'), findsNothing);
    await ouvrir(t, '${AppRoutes.opportunites}/fils/${partage['filId']}');
    await attendre(t, find.byIcon(Icons.lock_outline_rounded), secondes: 20);
    expect(find.textContaining('Routage'), findsNothing);
    await capture(t, '76_ancien_lien_refuse');
    await revenir(t, AppRoutes.dashboardEnseignant);
    await deconnecter(t);
    binding.reportData = {...?binding.reportData, 'parcoursTermine': true};
  }, timeout: const Timeout(Duration(minutes: 20)));
}
