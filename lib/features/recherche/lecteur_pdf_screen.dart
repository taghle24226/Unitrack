import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_routes.dart';
import '../../core/l10n/langue.dart';
import '../../core/providers/recherche_provider.dart';
import '../../core/widgets/ui.dart';
import '../../services/recherche/passage.dart';

final _octetsProvider = FutureProvider.autoDispose.family<Uint8List, String>(
    (ref, url) => ref.watch(telechargeurProvider)(url));

/// Document d'origine, ouvert à la page citée.
class LecteurPdfScreen extends ConsumerWidget {
  final Passage passage;
  const LecteurPdfScreen({super.key, required this.passage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = passage.source.url!;
    return Scaffold(
      appBar: barreApp(passage.source.titre, accueil: AppRoutes.splash),
      body: VueAsync(
        valeur: ref.watch(_octetsProvider(url)),
        reessayer: () => ref.invalidate(_octetsProvider(url)),
        contenu: (octets) => Column(children: [
          Padding(
            padding: margesPage(context).copyWith(bottom: 8),
            child: BandeauInfo(
              '${t('page {n}', {
                    'n': passage.page
                  })} · « ${_court(passage.texte)} »',
              icone: Icons.format_quote_rounded,
            ),
          ),
          Expanded(
            child: PdfViewer.data(
              octets,
              sourceName: url,
              initialPageNumber: passage.page ?? 1,
              params: PdfViewerParams(backgroundColor: context.bgColor),
            ),
          ),
        ]),
      ),
    );
  }

  static String _court(String s) => s.length <= 140
      ? s
      : '${s.substring(0, s.lastIndexOf(' ', 140).clamp(60, 140))}…';
}
