import 'dart:convert';

import 'package:http/http.dart' as http;

/// Modèle de langue remplaçable. Il reçoit un texte et renvoie du JSON : il n'a
/// aucun outil, aucun accès à la base et n'écrit nulle part.
abstract interface class Redacteur {
  Future<bool> disponible();
  Future<Map<String, dynamic>> generer({
    required String consigne,
    required String donnees,
    required Map<String, dynamic> schema,
    int longueurMax,
  });
}

/// Qwen3-1.7B servi par llama.cpp sur la machine de développement
/// (`tool/ia/serveur.sh`).
class ServiceLocal implements Redacteur {
  final Uri _adresse;
  final http.Client _client;

  /// Seule la machine elle-même est acceptée : aucune question ni aucun cours
  /// ne part vers un tiers. 10.0.2.2 la désigne depuis l'émulateur Android.
  ServiceLocal(String adresse, [http.Client? client])
      : _adresse = Uri.parse(adresse),
        _client = client ?? http.Client() {
    if (!const {'127.0.0.1', 'localhost', '10.0.2.2'}.contains(_adresse.host)) {
      throw ArgumentError('Le service de l\'assistant doit être local');
    }
  }

  @override
  Future<bool> disponible() async {
    try {
      final r = await _client
          .get(_adresse.resolve('/health'))
          .timeout(const Duration(seconds: 2));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Map<String, dynamic>> generer({
    required String consigne,
    required String donnees,
    required Map<String, dynamic> schema,
    int longueurMax = 700,
  }) async {
    final r = await _client
        .post(
          _adresse.resolve('/v1/chat/completions'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'messages': [
              {'role': 'system', 'content': consigne},
              {'role': 'user', 'content': donnees},
            ],
            'temperature': 0,
            'seed': 1,
            'max_tokens': longueurMax,
            'chat_template_kwargs': {'enable_thinking': false},
            'response_format': {
              'type': 'json_schema',
              'json_schema': {'name': 'sortie', 'schema': schema},
            },
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (r.statusCode != 200) {
      throw http.ClientException('Assistant : réponse ${r.statusCode}');
    }
    final corps = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    final texte = corps['choices'][0]['message']['content'] as String;
    return jsonDecode(texte) as Map<String, dynamic>;
  }
}
