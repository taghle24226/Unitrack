import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_colors.dart';
import 'core/constants/app_strings.dart';
import 'core/l10n/langue.dart';
import 'core/providers/affichage_provider.dart';
import 'core/providers/donnees_providers.dart';
import 'core/providers/rappels_provider.dart';
import 'core/providers/settings_provider.dart';
import 'core/router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/responsive_scaffold.dart';
import 'core/widgets/verre.dart';
import 'features/auth/providers/session_provider.dart';
import 'models/user_model.dart';

class UniTrackApp extends ConsumerWidget {
  const UniTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    Langue.courante = locale.languageCode;
    final affichage = ref.watch(prefsAffichageProvider);
    final opaque =
        affichage.sansTransparence || ref.watch(appareilLentProvider);
    ref.watch(synchroRappelsProvider);
    // Le fuseau arrive avec la fiche de l'établissement, parfois après les
    // écrans : leurs heures sont alors réécrites.
    ref.watch(fuseauProvider);
    ref.listen(fuseauProvider, (_, __) {
      void redessiner(Element e) {
        e.markNeedsBuild();
        e.visitChildren(redessiner);
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) (context as Element).visitChildren(redessiner);
      });
    });
    final accent = switch (
        ref.watch(currentUserProvider.select((u) => u.valueOrNull?.role))) {
      UserRole.enseignant => AccentRole.sarcelle,
      UserRole.scolarite => AccentRole.violet,
      _ => AccentRole.indigo,
    };
    ThemeData theme(Brightness l, {bool contraste = false}) =>
        AppTheme.theme(l, accent: accent, contraste: contraste);

    return MaterialApp.router(
      // Un changement de langue reconstruit tous les textes, y compris ceux
      // des écrans déjà ouverts.
      key: ValueKey(locale.languageCode),
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      highContrastTheme: theme(Brightness.light, contraste: true),
      highContrastDarkTheme: theme(Brightness.dark, contraste: true),
      themeMode: ref.watch(themeProvider),
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
              disableAnimations:
                  media.disableAnimations || affichage.sansAnimations),
          child: Affichage(
            opaque: opaque,
            // Écrans sans barre de titre : la barre d'état suit le thème.
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: Theme.of(context).brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              // La navigation est au-dessus des écrans : ses infobulles ont
              // besoin de leur propre couche.
              child: Overlay.wrap(child: CadreNavigation(child: child!)),
            ),
          ),
        );
      },
    );
  }
}
