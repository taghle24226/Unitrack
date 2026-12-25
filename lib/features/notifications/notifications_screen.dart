import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/donnees_providers.dart';
import '../../core/providers/firebase_providers.dart';
import '../../core/providers/notification_provider.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/ui.dart';
import '../auth/providers/session_provider.dart';
import '../recrutement/presentation/avis.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  void _marquerLues(WidgetRef ref, Iterable<AppNotification> notifications) {
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    final ids = [
      for (final n in notifications)
        if (!n.isRead && n.avis == null) n.id,
    ];
    final avis = [
      for (final n in notifications)
        if (!n.isRead && n.avis != null) n.id,
    ];
    if (avis.isNotEmpty) {
      ref.read(backendProvider).appeler(
          'reseau.lu', {if (avis.length == 1) 'id': avis.single}).ignore();
    }
    if (uid == null || ids.isEmpty) return;
    ref.read(repositoryProvider).marquerLues(uid, ids).ignore();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationProvider);
    final nonLues = ref.watch(unreadCountProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barreApp(
          nonLues > 0
              ? t('Notifications ({nonLues})', {'nonLues': nonLues})
              : t('Notifications'),
          accueil: AppRoutes.splash,
          actions: [
            if (nonLues > 0)
              TextButton(
                onPressed: () => _marquerLues(ref, notifications),
                child: Text(t('Tout lire'),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
          ],
          verre: true),
      body: notifications.isEmpty
          ? EtatVide(
              icone: Icons.notifications_none_rounded,
              titre: t('Aucune notification'),
              message: t('Vous êtes à jour !'),
            )
          : ListView.builder(
              padding: margesPage(context, sousBarre: true),
              itemCount: notifications.length,
              itemBuilder: (_, i) => _CarteNotif(
                notif: notifications[i],
                onTap: () {
                  _marquerLues(ref, [notifications[i]]);
                  switch (notifications[i].avis) {
                    case final avis?:
                      suivreAvis(context, ref, avis);
                    case null:
                      context.ouvrir(notifications[i].route);
                  }
                },
              ),
            ),
    );
  }
}

class _CarteNotif extends StatelessWidget {
  final AppNotification notif;
  final VoidCallback onTap;
  const _CarteNotif({required this.notif, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        label: notif.isRead ? null : t('Non lue'),
        child: Carte(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          bordure: notif.isRead ? null : notif.color.withAlpha(120),
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: notif.color.withAlpha(context.isDark ? 50 : 28),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(notif.icon, color: notif.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notif.title,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: notif.isRead
                                ? FontWeight.w500
                                : FontWeight.w700,
                            color: context.textPrimaryColor)),
                    const SizedBox(height: 3),
                    Text(notif.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: context.textSecondaryColor)),
                    const SizedBox(height: 5),
                    Text(
                        [
                          ilYA(notif.createdAt),
                          if (notif.caduque) t('plus d\'actualité'),
                        ].join(' · '),
                        style: TextStyle(
                            fontSize: 11, color: context.textHintColor)),
                  ],
                ),
              ),
              if (!notif.isRead)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsetsDirectional.only(start: 6, top: 6),
                  decoration:
                      BoxDecoration(color: notif.color, shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      );
}
