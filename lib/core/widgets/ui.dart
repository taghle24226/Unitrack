import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/auth_service.dart';
import '../../services/unitrack_repository.dart';
import '../constants/app_colors.dart';

// ── Navigation ────────────────────────────────────────────────────────────────

/// Vrai entre un appui et l'affichage de l'écran demandé.
bool _ouvertureEnCours = false;

extension NavigationX on BuildContext {
  /// Empile un écran. Le geste de retour iOS et le bouton retour Android
  /// ramènent ainsi à l'écran précédent. Un double appui n'empile qu'une fois.
  void ouvrir(String route) {
    if (_ouvertureEnCours || !(ModalRoute.of(this)?.isCurrent ?? true)) return;
    _ouvertureEnCours = true;
    WidgetsBinding.instance.endOfFrame
        .whenComplete(() => _ouvertureEnCours = false);
    push(route);
  }

  /// Revient en arrière, ou à [accueil] si l'écran a été ouvert directement.
  void retour(String accueil) =>
      // `maybePop` laisse une saisie en cours demander confirmation.
      canPop() ? Navigator.of(this).maybePop() : go(accueil);
}

class AppBackButton extends StatelessWidget {
  /// Destination s'il n'y a rien à dépiler.
  final String accueil;
  final Color? color;

  const AppBackButton({super.key, required this.accueil, this.color});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Retour',
        icon: Icon(Icons.arrow_back_ios_new_rounded,
            size: 20, color: color ?? context.textPrimaryColor),
        onPressed: () => context.retour(accueil),
      );
}

AppBar barreApp(String titre,
        {required String accueil, List<Widget>? actions}) =>
    AppBar(
      title: Text(titre),
      leading: AppBackButton(accueil: accueil),
      actions: actions,
    );

/// Demande confirmation avant de quitter un écran contenant une saisie non
/// enregistrée, quel que soit le moyen utilisé (bouton, geste, touche retour).
class GardeSaisie extends StatelessWidget {
  final bool modifie;
  final Widget child;
  const GardeSaisie({super.key, required this.modifie, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !modifie,
        onPopInvokedWithResult: (sorti, _) async {
          if (sorti) return;
          final navigateur = Navigator.of(context);
          if (await confirmer(
            context,
            titre: 'Quitter sans enregistrer ?',
            message: 'Vos modifications seront perdues.',
            action: 'Quitter',
            danger: true,
          )) {
            navigateur.pop();
          }
        },
        child: child,
      );
}

/// Marges d'une page : encoche, barre d'accueil iOS, et colonne centrée sur
/// tablette.
EdgeInsets margesPage(BuildContext context, {double haut = 8}) {
  final ecran = MediaQuery.sizeOf(context).width;
  final zone = MediaQuery.paddingOf(context);
  double cote(double encoche) =>
      [16 + encoche, (ecran - 760) / 2].reduce((a, b) => a > b ? a : b);
  return EdgeInsets.fromLTRB(
      cote(zone.left), haut, cote(zone.right), 16 + zone.bottom);
}

// ── Messages ──────────────────────────────────────────────────────────────────

void afficherMessage(BuildContext context, String message,
    {bool erreur = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: erreur ? AppColors.dangerFonce : AppColors.successFonce,
      behavior: SnackBarBehavior.floating,
      // Au-dessus des boutons d'enregistrement placés en bas d'écran.
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 84),
    ));
}

/// Enregistrement commun à tous les formulaires : un seul envoi à la fois, et
/// un message de succès uniquement après la réponse du serveur.
mixin SoumissionMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool envoi = false;

  /// Renvoie `true` si l'opération est enregistrée (ou en attente du réseau).
  ///
  /// [enLigne] : l'opération n'a de sens que confirmée par le serveur
  /// (publication des résultats). Elle n'est jamais annoncée « en attente ».
  Future<bool> soumettre(
    Future<void> Function() operation, {
    required String succes,
    Future<void> Function()? avant,
    bool enLigne = false,
  }) async {
    if (envoi) return false;
    FocusScope.of(context).unfocus();
    setState(() => envoi = true);
    try {
      // Un envoi de fichier peut durer : il a son propre délai.
      await avant?.call();
      final Ecriture resultat;
      if (enLigne) {
        await operation();
        resultat = Ecriture.confirmee;
      } else {
        resultat = await ecrire(operation());
      }
      if (mounted) {
        afficherMessage(
          context,
          resultat == Ecriture.confirmee
              ? succes
              : 'Hors connexion : l\'envoi se fera au retour du réseau.',
        );
      }
      return true;
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
      return false;
    } finally {
      if (mounted) setState(() => envoi = false);
    }
  }
}

Future<bool> confirmer(
  BuildContext context, {
  required String titre,
  required String message,
  required String action,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titre),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(backgroundColor: AppColors.dangerFonce)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

// ── États d'affichage ─────────────────────────────────────────────────────────

class EtatVide extends StatelessWidget {
  final IconData icone;
  final String titre;
  final String? message;
  final Widget? action;

  const EtatVide({
    super.key,
    required this.icone,
    required this.titre,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(context.isDark ? 45 : 20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(icone, color: AppColors.primary, size: 34),
              ),
              const SizedBox(height: 16),
              Text(titre,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor)),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(message!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: context.textSecondaryColor)),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      );
}

/// Affiche chargement, erreur (avec « Réessayer ») ou contenu.
class VueAsync<T> extends StatelessWidget {
  final AsyncValue<T> valeur;
  final Widget Function(T) contenu;
  final VoidCallback? reessayer;

  const VueAsync({
    super.key,
    required this.valeur,
    required this.contenu,
    this.reessayer,
  });

  @override
  Widget build(BuildContext context) => valeur.when(
        skipLoadingOnReload: true,
        data: contenu,
        loading: () => const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(semanticsLabel: 'Chargement'),
          ),
        ),
        error: (e, _) => EtatVide(
          icone: Icons.cloud_off_rounded,
          titre: 'Chargement impossible',
          message: messageErreur(e),
          action: reessayer == null
              ? null
              : OutlinedButton.icon(
                  onPressed: reessayer,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Réessayer'),
                ),
        ),
      );
}

class BandeauErreur extends StatelessWidget {
  final String message;
  const BandeauErreur(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final couleur = context.isDark ? AppColors.danger : AppColors.dangerFonce;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.danger.withAlpha(context.isDark ? 40 : 22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.danger.withAlpha(60)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: couleur, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child:
                  Text(message, style: TextStyle(color: couleur, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Encart d'information.
class BandeauInfo extends StatelessWidget {
  final String message;
  final IconData icone;
  final Color couleur;

  const BandeauInfo(
    this.message, {
    super.key,
    this.icone = Icons.info_outline_rounded,
    this.couleur = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: couleur.withAlpha(context.isDark ? 40 : 20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: couleur.withAlpha(60)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: couleur, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: context.textPrimaryColor)),
            ),
          ],
        ),
      );
}

// ── Composants ────────────────────────────────────────────────────────────────

class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icone;
  final bool chargement;
  final VoidCallback? onPressed;
  final LinearGradient gradient;

  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icone,
    this.chargement = false,
    this.gradient = AppColors.primaryGradient,
  });

  @override
  Widget build(BuildContext context) {
    final actif = onPressed != null && !chargement;
    return ConstrainedBox(
      constraints:
          const BoxConstraints(minHeight: 50, minWidth: double.infinity),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: actif ? gradient : null,
          color: actif ? null : context.borderColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            if (actif)
              BoxShadow(
                color: gradient.colors.first.withAlpha(60),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: ElevatedButton(
          onPressed: actif ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            disabledForegroundColor: context.textSecondaryColor,
          ),
          child: chargement
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.textSecondaryColor,
                    semanticsLabel: 'Envoi en cours',
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icone != null) ...[
                      Icon(icone, size: 18),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Carte standard, cliquable avec un retour visuel si [onTap] est fourni.
class Carte extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? bordure;

  const Carte({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.bordure,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Material(
          color: context.surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: bordure ?? context.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class Etiquette extends StatelessWidget {
  final String texte;
  final Color couleur;
  final IconData? icone;

  const Etiquette(this.texte, {super.key, required this.couleur, this.icone});

  @override
  Widget build(BuildContext context) {
    final encre = context.encre(couleur);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: couleur.withAlpha(context.isDark ? 50 : 28),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[
            Icon(icone, size: 12, color: encre),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(texte,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: encre)),
          ),
        ],
      ),
    );
  }
}

class TitreSection extends StatelessWidget {
  final String titre;
  final LinearGradient gradient;
  final Widget? action;

  const TitreSection(
    this.titre, {
    super.key,
    this.gradient = AppColors.primaryGradient,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(titre,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor,
                      letterSpacing: -0.3)),
            ),
          ),
          if (action != null) action!,
        ],
      );
}
