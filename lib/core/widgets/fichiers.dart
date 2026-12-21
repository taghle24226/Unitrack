import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/unitrack_repository.dart';
import '../constants/app_colors.dart';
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
        afficherMessage(context, 'Fichier trop volumineux (20 Mo maximum).',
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
          "Impossible d'ouvrir ce fichier. Vérifiez les autorisations.",
          erreur: true);
    }
    return null;
  }
}

Future<void> ouvrirFichier(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  // Seules les adresses web sont ouvertes : le lien vient de la base.
  final valide = uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
  var ouvert = false;
  try {
    ouvert =
        valide && await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ouvert && context.mounted) {
    afficherMessage(context, "Impossible d'ouvrir ce fichier.", erreur: true);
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
        bordure: AppColors.primary.withAlpha(60),
        onTap: () => ouvrirFichier(context, url),
        child: Row(
          children: [
            const Icon(Icons.attach_file_rounded, color: AppColors.primary),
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
      bordure: joint ? AppColors.primary.withAlpha(120) : null,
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
              color: joint ? AppColors.primary : context.textSecondaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fichier?.nom ?? 'Joindre un fichier',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: joint
                            ? context.encre(AppColors.primary)
                            : context.textPrimaryColor)),
                Text(
                    joint
                        ? 'Appuyez pour retirer'
                        : 'PDF, image, ZIP… 20 Mo maximum',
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
