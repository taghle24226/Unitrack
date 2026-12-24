import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:timezone/data/latest_10y.dart' as tz;
import 'package:uni_track/services/rappels_service.dart';

/// Rappels réels du système : programmation, déplacement, annulation et
/// affichage. L'autorisation doit déjà être accordée, voir docs/TEST_REPORT.md.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('programmer, déplacer, annuler, afficher', (_) async {
    tz.initializeTimeZones();
    final systeme = RappelsSysteme();
    final plugin = FlutterLocalNotificationsPlugin();
    await systeme.initialiser((_) {});
    addTearDown(plugin.cancelAll);
    await plugin.cancelAll();
    expect(await systeme.demanderAutorisation(), isTrue);

    Rappel rappel(int id, Duration dans) => Rappel(
          id: id,
          date: DateTime.now().add(dans),
          titre: 'Essai $id',
          texte: 'Échéance fictive',
          route: '/etudiant/devoirs/d$id/rendu',
        );
    final proche = rappel(1, const Duration(seconds: 5));
    final demain = rappel(2, const Duration(days: 1));
    await synchroniserRappels(systeme, [proche, demain]);
    expect(await systeme.programmes(), {1: proche.charge, 2: demain.charge});

    // Échéance déplacée, puis devoir rendu.
    final reporte = rappel(2, const Duration(days: 3));
    await synchroniserRappels(systeme, [proche, reporte]);
    expect((await systeme.programmes())[2], reporte.charge);
    await synchroniserRappels(systeme, [proche]);
    expect((await systeme.programmes()).keys, isNot(contains(2)));

    // Le système affiche le rappel, avec l'écran à ouvrir.
    final chrono = Stopwatch()..start();
    ActiveNotification? affiche;
    while (affiche == null && chrono.elapsed < const Duration(minutes: 3)) {
      await Future<void>.delayed(const Duration(seconds: 1));
      affiche = (await plugin.getActiveNotifications())
          .where((n) => n.id == 1)
          .firstOrNull;
    }
    expect(affiche?.title, 'Essai 1');
    debugPrint('Rappel affiché ${chrono.elapsed.inSeconds} s après la '
        'programmation (prévu à 5 s)');
    expect(await systeme.programmes(), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
