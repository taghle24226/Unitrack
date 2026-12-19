import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/parse.dart';
import '../../../models/promo.dart';
import '../../../models/resultat_model.dart';
import '../../../models/user_model.dart';
import '../../../services/pdf_service.dart';
import '../../auth/providers/session_provider.dart';

class BulletinScreen extends ConsumerStatefulWidget {
  const BulletinScreen({super.key});

  @override
  ConsumerState<BulletinScreen> createState() => _BulletinScreenState();
}

class _BulletinScreenState extends ConsumerState<BulletinScreen> {
  String? _choix;
  bool _export = false;

  Future<void> _exporter(
      BuildContext bouton, UserModel user, ResultatModel resultat) async {
    if (_export) return;
    final boite = bouton.findRenderObject() as RenderBox?;
    final origine =
        boite == null ? null : boite.localToGlobal(Offset.zero) & boite.size;
    setState(() => _export = true);
    try {
      final service = PdfService();
      final pdf = await service.genererBulletin(user: user, resultat: resultat);
      await service.partager(pdf,
          nom: 'bulletin_${resultat.semestre}_${resultat.anneeUniv}',
          origine: origine);
    } catch (_) {
      if (mounted) {
        afficherMessage(context, 'Le PDF n\'a pas pu être créé. Réessayez.',
            erreur: true);
      }
    } finally {
      if (mounted) setState(() => _export = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar:
          barreApp('Bulletin de notes', accueil: AppRoutes.dashboardEtudiant),
      body: VueAsync(
        valeur: ref.watch(mesResultatsProvider),
        reessayer: () => ref.invalidate(mesResultatsProvider),
        contenu: (resultats) {
          if (resultats.isEmpty || user == null) {
            return EtatVide(
              icone: Icons.picture_as_pdf_rounded,
              titre: 'Aucun bulletin publié',
              message:
                  'Votre bulletin sera disponible ici dès que la scolarité '
                  'aura publié les résultats du semestre.',
              action: OutlinedButton(
                onPressed: () => context.ouvrir(AppRoutes.notes),
                child: const Text('Voir mes notes'),
              ),
            );
          }
          final r = resultats.where((r) => r.id == _choix).firstOrNull ??
              resultats.first;
          return ListView(
            padding: margesPage(context),
            children: [
              if (resultats.length > 1) ...[
                ChoixPastilles<String>(
                  options: [
                    for (final r in resultats)
                      (r.id, '${r.semestre} ${r.anneeUniv}'),
                  ],
                  valeur: r.id,
                  onChange: (id) => setState(() => _choix = id),
                ),
                const SizedBox(height: 12),
              ],
              _Entete(user, r),
              const SizedBox(height: 16),
              _Tableau(r),
              const SizedBox(height: 20),
              Builder(
                builder: (bouton) => GradientButton(
                  label: 'Télécharger le bulletin PDF',
                  icone: Icons.download_rounded,
                  chargement: _export,
                  onPressed: () => _exporter(bouton, user, r),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Entete extends StatelessWidget {
  final UserModel user;
  final ResultatModel resultat;
  const _Entete(this.user, this.resultat);

  @override
  Widget build(BuildContext context) => BandeauPage(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bulletin officiel · ${resultat.anneeUniv}',
                style: const TextStyle(color: Colors.white, fontSize: 12)),
            const SizedBox(height: 10),
            Text(user.nomComplet,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 20)),
            Text(
                '${Promo.de(user)?.label ?? ''} · ${Semestre.label(resultat.semestre)}',
                style: const TextStyle(color: Colors.white, fontSize: 13)),
            if (resultat.publieAt != null)
              Text('Publié le ${dateCourte(resultat.publieAt!)}',
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 20,
              runSpacing: 10,
              children: [
                for (final (label, valeur) in [
                  (
                    'Moyenne',
                    '${resultat.moyenneGenerale.toStringAsFixed(2)}/20'
                  ),
                  ('Mention', resultat.mention),
                  ('Crédits', '${resultat.credits} ECTS'),
                  ('Décision', resultat.statut),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11)),
                      Text(valeur,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      );
}

class _Tableau extends StatelessWidget {
  final ResultatModel resultat;
  const _Tableau(this.resultat);

  static String _fmt(Object? v) => lireDouble(v)?.toStringAsFixed(1) ?? '—';

  @override
  Widget build(BuildContext context) {
    Widget cellule(String texte, {Color? couleur, bool gras = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Text(texte,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: gras ? FontWeight.w700 : FontWeight.normal,
                  color: couleur ?? context.textPrimaryColor)),
        );
    final gris = context.textSecondaryColor;
    return Carte(
      padding: EdgeInsets.zero,
      child: Table(
        columnWidths: const {0: FlexColumnWidth(3)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: TableBorder(
            horizontalInside:
                BorderSide(color: context.borderColor, width: 0.5)),
        children: [
          TableRow(
            decoration: BoxDecoration(color: context.surfaceVariantColor),
            children: [
              for (final t in const [
                'Matière',
                'TD',
                'TP',
                'Exam',
                'Moy.',
                'Abs.'
              ])
                cellule(t, couleur: gris, gras: true),
            ],
          ),
          for (final l in resultat.lignes)
            TableRow(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                child: Text('${l['matiere'] ?? '—'}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textPrimaryColor)),
              ),
              cellule(_fmt(l['td'])),
              cellule(_fmt(l['tp'])),
              cellule(_fmt(l['exam'])),
              cellule(_fmt(l['moyenne']),
                  gras: true,
                  couleur: context.encre(
                      AppColors.noteColor(lireDouble(l['moyenne']) ?? 0))),
              cellule('${l['absences'] ?? 0}', couleur: gris),
            ]),
        ],
      ),
    );
  }
}
