import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppNotification {
  final String id;
  final String title;
  final String body;
  final IconData icon;
  final Color color;
  final DateTime createdAt;
  final bool isRead;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
    required this.createdAt,
    this.isRead = false,
  });

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        title: title,
        body: body,
        icon: icon,
        color: color,
        createdAt: createdAt,
        isRead: isRead ?? this.isRead,
      );
}

class NotificationNotifier extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() => [
        AppNotification(
          id: '1',
          title: 'Nouveaux résultats publiés',
          body: 'Les résultats du semestre S2 sont disponibles.',
          icon: Icons.grade_rounded,
          color: Color(0xFF00C07F),
          createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
        ),
        AppNotification(
          id: '2',
          title: 'Nouveau devoir',
          body: 'TP 3 — Tri rapide (Algorithmique) à rendre avant le 20 Avr.',
          icon: Icons.assignment_rounded,
          color: Color(0xFF4F6EF7),
          createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
        AppNotification(
          id: '3',
          title: 'EDT mis à jour',
          body: "L'emploi du temps de la semaine 17 a été modifié.",
          icon: Icons.calendar_today_rounded,
          color: Color(0xFFFFB300),
          createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        ),
        AppNotification(
          id: '4',
          title: 'Absence justifiée',
          body: 'Votre absence du 14 Avr. a été validée par la scolarité.',
          icon: Icons.check_circle_rounded,
          color: Color(0xFF7C5CBF),
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
          isRead: true,
        ),
      ];

  void markAsRead(String id) {
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: true) else n,
    ];
  }

  void markAllAsRead() {
    state = state.map((n) => n.copyWith(isRead: true)).toList();
  }

  void addNotification(AppNotification notification) {
    state = [notification, ...state];
  }

  int get unreadCount => state.where((n) => !n.isRead).length;
}

final notificationProvider =
    NotifierProvider<NotificationNotifier, List<AppNotification>>(
  NotificationNotifier.new,
);
