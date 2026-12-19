import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─── Theme Mode ───────────────────────────────────────────────────────────────

class ThemeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() => ThemeMode.light;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    state = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
  }

  Future<void> toggle() async {
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, state == ThemeMode.dark ? 'dark' : 'light');
  }

  bool get isDark => state == ThemeMode.dark;
}

final themeProvider =
    NotifierProvider<ThemeNotifier, ThemeMode>(ThemeNotifier.new);

// ─── Locale ───────────────────────────────────────────────────────────────────

class LocaleNotifier extends Notifier<Locale> {
  static const _key = 'locale';

  @override
  Locale build() => const Locale('fr');

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key) ?? 'fr';
    state = Locale(saved);
  }

  Future<void> setLocale(String languageCode) async {
    state = Locale(languageCode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, languageCode);
  }
}

final localeProvider =
    NotifierProvider<LocaleNotifier, Locale>(LocaleNotifier.new);

// ─── Supported languages ──────────────────────────────────────────────────────

const supportedLocales = [
  Locale('fr'),
  Locale('ar'),
  Locale('en'),
];

const languageNames = {
  'fr': 'Français',
  'ar': 'العربية',
  'en': 'English',
};

const languageFlags = {
  'fr': '🇫🇷',
  'ar': '🇩🇿',
  'en': '🇬🇧',
};

// ─── Préférences de notifications ─────────────────────────────────────────────
enum CategorieNotif {
  devoirs(parDefaut: true),
  notes(parDefaut: true),
  messages(parDefaut: false);

  final bool parDefaut;
  const CategorieNotif({required this.parDefaut});
}

class PrefsNotifNotifier extends Notifier<Map<CategorieNotif, bool>> {
  static String _cle(CategorieNotif c) => 'notif_${c.name}';

  @override
  Map<CategorieNotif, bool> build() =>
      {for (final c in CategorieNotif.values) c: c.parDefaut};

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    state = {
      for (final c in CategorieNotif.values)
        c: prefs.getBool(_cle(c)) ?? c.parDefaut,
    };
  }

  Future<void> definir(CategorieNotif categorie, bool active) async {
    state = {...state, categorie: active};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cle(categorie), active);
  }
}

final prefsNotifProvider =
    NotifierProvider<PrefsNotifNotifier, Map<CategorieNotif, bool>>(
        PrefsNotifNotifier.new);
