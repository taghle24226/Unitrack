import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/l10n/langue.dart';
import '../models/devoir_model.dart';

/// Rappel système d'une échéance, programmé sur l'appareil.
///
/// À ne pas confondre avec les notifications de l'application, déduites des
/// données à l'ouverture, ni avec un envoi à distance (push), qui n'existe pas.
class Rappel {
  final int id;
  final DateTime date;
  final String titre, texte, route;
  const Rappel(
      {required this.id,
      required this.date,
      required this.titre,
      required this.texte,
      required this.route});

  /// Retrouve ce rappel parmi ceux déjà programmés : la date fait partie de la
  /// charge, donc une échéance modifiée donne un rappel différent.
  String get charge => '$route|${date.millisecondsSinceEpoch}|$titre|$texte';

  static String? routeDe(String? charge) {
    final route = charge?.split('|').first;
    return route != null && route.startsWith('/etudiant/devoirs/')
        ? route
        : null;
  }
}

/// Rappels voulus : 24 h et 2 h avant chaque échéance encore à rendre.
List<Rappel> rappelsPour(
  Iterable<DevoirModel> aRendre,
  DateTime maintenant, {
  required String Function(DevoirModel) titre,
  required String Function(DevoirModel, int heures) texte,
}) {
  final rappels = [
    for (final d in aRendre)
      for (final heures in const [24, 2])
        if (d.deadline.subtract(Duration(hours: heures)) case final date
            when date.isAfter(maintenant))
          Rappel(
            id: _id('${d.id}/$heures'),
            date: date,
            titre: titre(d),
            texte: texte(d, heures),
            route: '/etudiant/devoirs/${d.id}/rendu',
          ),
  ]..sort((a, b) => a.date.compareTo(b.date));
  // iOS n'en conserve que 64 : les plus proches suffisent, la suite est
  // programmée à la prochaine ouverture.
  return rappels.take(60).toList();
}

/// Identifiant stable sur 31 bits. `hashCode` changerait d'un lancement à
/// l'autre.
int _id(String cle) =>
    cle.codeUnits.fold(17, (h, c) => (h * 31 + c) & 0x7fffffff);

/// Accès aux notifications du système. Remplacé dans les tests.
abstract interface class PlanificateurRappels {
  /// `false` sur le web, où aucun rappel n'est programmé.
  bool get disponible;
  Future<void> initialiser(void Function(String route) ouvrir);
  Future<bool> demanderAutorisation();
  Future<Map<int, String>> programmes();
  Future<void> programmer(Rappel rappel);
  Future<void> annuler(int id);
}

/// Aligne les rappels programmés sur ceux voulus. Relancée à chaque changement
/// de devoir ou de rendu : un devoir rendu ou une échéance déplacée annule les
/// anciens rappels.
Future<void> synchroniserRappels(
    PlanificateurRappels systeme, List<Rappel> voulus) async {
  final actuels = await systeme.programmes();
  final parId = {for (final r in voulus) r.id: r};
  for (final MapEntry(key: id, value: charge) in actuels.entries) {
    if (parId[id]?.charge != charge) await systeme.annuler(id);
  }
  for (final r in voulus) {
    if (actuels[r.id] != r.charge) await systeme.programmer(r);
  }
}

class RappelsSysteme implements PlanificateurRappels {
  final _plugin = FlutterLocalNotificationsPlugin();

  @override
  bool get disponible =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialiser(void Function(String route) ouvrir) async {
    if (!disponible) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_rappel'),
        // L'autorisation n'est demandée que si l'étudiant active les rappels.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (Rappel.routeDe(r.payload) case final route?) ouvrir(route);
      },
    );
    // Application fermée, ouverte par le rappel.
    final lancement = await _plugin.getNotificationAppLaunchDetails();
    if (lancement?.didNotificationLaunchApp ?? false) {
      if (Rappel.routeDe(lancement!.notificationResponse?.payload)
          case final route?) {
        ouvrir(route);
      }
    }
  }

  @override
  Future<bool> demanderAutorisation() async {
    if (!disponible) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }
    return await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: false, sound: true) ??
        false;
  }

  @override
  Future<Map<int, String>> programmes() async => !disponible
      ? const {}
      : {
          for (final r in await _plugin.pendingNotificationRequests())
            r.id: r.payload ?? '',
        };

  @override
  Future<void> programmer(Rappel r) async {
    if (!disponible) return;
    await _plugin.zonedSchedule(
      id: r.id,
      title: r.titre,
      body: r.texte,
      payload: r.charge,
      // Une échéance est un instant : l'exprimer en UTC suffit.
      scheduledDate: tz.TZDateTime.from(r.date, tz.UTC),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'echeances',
          t('Échéances'),
          channelDescription: t('Rappels avant la date limite d\'un devoir'),
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      // À quelques minutes près : évite l'autorisation d'alarme exacte.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> annuler(int id) async {
    if (disponible) await _plugin.cancel(id: id);
  }
}
