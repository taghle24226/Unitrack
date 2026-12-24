import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/assistant/assistant.dart';
import '../../services/assistant/redacteur.dart';
import '../../services/recherche/passage.dart';
import 'recherche_provider.dart';

/// Adresse du service de rédaction de développement (`tool/ia/serveur.sh`),
/// donnée à la compilation. Ignorée en Release, comme les émulateurs.
const _adresse = String.fromEnvironment('ASSISTANT_LOCAL');

/// Service proposé dans les réglages, `null` s'il n'est pas configuré.
final serviceRedactionProvider = Provider<Redacteur?>(
    (_) => _adresse.isEmpty || kReleaseMode ? null : ServiceLocal(_adresse));

/// Assistant de la session. Sans modèle, il recopie les cours.
final assistantProvider = Provider.autoDispose<Assistant>((ref) => Assistant(
    ref.watch(experimentalProvider.select((e) => e.redaction))
        ? ref.watch(serviceRedactionProvider)
        : null));

/// Passages sur lesquels l'assistant peut s'appuyer : les cours et leurs
/// documents. Les consignes de devoir en sont exclues.
final passagesAssistantProvider = Provider.autoDispose<List<Passage>>((ref) => [
      for (final p
          in ref.watch(indexProvider).valueOrNull?.index.lexical.passages ??
              const <Passage>[])
        if (p.source.type != TypeSource.devoir) p,
    ]);
