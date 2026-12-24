import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/auth_service.dart';
import '../../services/backend.dart';
import '../../services/unitrack_repository.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../providers/firebase_providers.dart';
import 'ui.dart';

class FichierChoisi {
  final String nom;

  /// Contenu lu en mémoire : le navigateur ne donne pas accès aux chemins.
  final Uint8List octets;
  const FichierChoisi(this.nom, this.octets);
}

/// Ouvre le sélecteur du système. Renvoie `null` en cas d'annulation ou de
/// refus, après avoir expliqué pourquoi.
Future<FichierChoisi?> choisirFichier(BuildContext context) async {
  try {
    final resultat = await FilePicker.platform.pickFiles(withData: true);
    final choix = resultat?.files.single;
    if (choix == null) return null;
    if (choix.size > UniTrackRepository.tailleMaxFichier) {
      if (context.mounted) {
        afficherMessage(context, t('Fichier trop volumineux (20 Mo maximum).'),
            erreur: true);
      }
      return null;
    }
    final octets = choix.bytes;
    if (octets == null) throw StateError('Fichier illisible');
    return FichierChoisi(choix.name, octets);
  } catch (_) {
    if (context.mounted) {
      afficherMessage(context,
          t('Impossible d\'ouvrir ce fichier. Vérifiez les autorisations.'),
          erreur: true);
    }
    return null;
  }
}

/// Adresse de lecture d'un fichier. Un chemin de stockage n'est pas public : le
/// serveur vérifie le droit, puis remet un lien valable cinq minutes.
Future<Uri> adresseFichier(Backend backend, String chemin) async {
  if (chemin.startsWith('institutions/')) {
    final r = await backend.appeler('fichier.ouvrir', {
      'institutionId': chemin.split('/')[1],
      'chemin': chemin,
    });
    return backend.lien('${r['billet']}');
  }
  final uri = Uri.parse(chemin);
  // Seules les adresses web sont ouvertes : le lien vient de la base.
  if (uri.scheme != 'https' && uri.scheme != 'http') {
    throw const FormatException('Adresse non prise en charge');
  }
  return uri;
}

/// Ouvre un fichier de l'établissement, ou un lien ajouté par un enseignant.
Future<void> ouvrirFichier(BuildContext context, String chemin) => ouvrirLien(
    context,
    () => adresseFichier(
        ProviderScope.containerOf(context, listen: false).read(backendProvider),
        chemin));

Future<void> ouvrirLien(
    BuildContext context, Future<Uri> Function() adresse) async {
  var ouvert = false;
  try {
    ouvert =
        await launchUrl(await adresse(), mode: LaunchMode.externalApplication);
  } on RefusBackend catch (e) {
    if (context.mounted) {
      afficherMessage(context, messageErreur(e), erreur: true);
    }
    return;
  } catch (_) {}
  if (!ouvert && context.mounted) {
    afficherMessage(context, t('Impossible d\'ouvrir ce fichier.'),
        erreur: true);
  }
}

/// Pièce jointe déjà en ligne.
class LienFichier extends StatelessWidget {
  final String url;
  final String? nom;
  const LienFichier(this.url, {super.key, this.nom});

  @override
  Widget build(BuildContext context) => Carte(
        padding: const EdgeInsets.all(12),
        bordure: context.accent.withAlpha(60),
        onTap: () => ouvrirFichier(context, url),
        child: Row(
          children: [
            Icon(Icons.attach_file_rounded, color: context.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(nom ?? UniTrackRepository.nomFichier(url),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: context.textPrimaryColor)),
            ),
            Icon(Icons.open_in_new_rounded,
                size: 18, color: context.textSecondaryColor),
          ],
        ),
      );
}

/// Choix d'une pièce jointe dans un formulaire.
class SelecteurFichier extends StatelessWidget {
  final FichierChoisi? fichier;
  final ValueChanged<FichierChoisi?> onChange;
  final bool actif;

  const SelecteurFichier({
    super.key,
    required this.fichier,
    required this.onChange,
    this.actif = true,
  });

  @override
  Widget build(BuildContext context) {
    final joint = fichier != null;
    return Carte(
      padding: const EdgeInsets.all(14),
      bordure: joint ? context.accent.withAlpha(120) : null,
      onTap: !actif
          ? null
          : () async {
              if (joint) return onChange(null);
              final choix = await choisirFichier(context);
              if (choix != null && context.mounted) onChange(choix);
            },
      child: Row(
        children: [
          Icon(Icons.attach_file_rounded,
              color: joint ? context.accent : context.textSecondaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fichier?.nom ?? t('Joindre un fichier'),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color:
                            joint ? context.accent : context.textPrimaryColor)),
                Text(
                    joint
                        ? t('Appuyez pour retirer')
                        : t('PDF, image, ZIP… 20 Mo maximum'),
                    style: TextStyle(
                        fontSize: 11, color: context.textSecondaryColor)),
              ],
            ),
          ),
          if (joint)
            Icon(Icons.close_rounded,
                color: context.textSecondaryColor, size: 20),
        ],
      ),
    );
  }
}
