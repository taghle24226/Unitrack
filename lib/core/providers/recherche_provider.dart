import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/cours_model.dart';
import '../../models/devoir_model.dart';
import '../../models/matiere_model.dart';
import '../../models/user_model.dart';
import '../../services/backend.dart';
import '../../services/recherche/encodeur.dart';
import '../../services/recherche/index_hybride.dart';
import '../../services/recherche/index_lexical.dart';
import '../../services/recherche/modele_e5.dart';
import '../../services/recherche/passage.dart';
import '../../services/recherche/texte_pdf.dart';
import '../../services/unitrack_repository.dart';
import '../constants/app_routes.dart';
import '../widgets/fichiers.dart' show adresseFichier;
import 'donnees_providers.dart';
import 'firebase_providers.dart';

// ── Contenus accessibles ─────────────────────────────────────────────────────

/// Une source et son texte. [texte] est `null` pour un fichier, lu à part.
typedef Contenu = ({SourceTexte source, String? texte});

/// Contenus que l'utilisateur peut déjà ouvrir dans l'application, et rien
/// d'autre : cours publiés et devoirs de sa promotion, ou ses propres cours et
/// devoirs pour un enseignant. Ni notes, ni rendus, ni messages.
///
/// La liste suit les flux de l'application : un cours retiré ou un changement
/// de promotion la réduit aussitôt.
final contenusProvider = Provider.autoDispose<AsyncValue<List<Contenu>>>((ref) {
  final role =
      ref.watch(currentUserProvider.select((u) => u.valueOrNull?.role));
  final AsyncValue<List<MatiereModel>> matieres;
  final AsyncValue<List<DevoirModel>> devoirs;
  final List<AsyncValue<List<CoursModel>>> cours;
  if (role == UserRole.etudiant) {
    matieres = ref.watch(mesMatieresProvider);
    devoirs = ref.watch(mesDevoirsProvider);
    cours = [
      for (final m in matieres.valueOrNull ?? const <MatiereModel>[])
        ref.watch(coursPubliesProvider(m.id)),
    ];
  } else if (role == UserRole.enseignant) {
    matieres = ref.watch(matieresEnseignantProvider);
    devoirs = ref.watch(devoirsEnseignantProvider);
    cours = [ref.watch(coursEnseignantProvider)];
  } else {
    return const AsyncData([]);
  }
  final enseignant = role == UserRole.enseignant;
  return combiner([matieres, devoirs, ...cours], () {
    final noms = {for (final m in matieres.requireValue) m.id: m.nom};
    SourceTexte source(
            String id, String titre, String matiereId, TypeSource type,
            {String? url}) =>
        SourceTexte(
          id: id,
          titre: titre,
          matiereId: matiereId,
          matiere: noms[matiereId] ?? '',
          type: type,
          url: url,
          route: switch (type) {
            _ when enseignant => AppRoutes.coursEnseignant,
            TypeSource.devoir => '/etudiant/devoirs/$id/rendu',
            _ => '/etudiant/matieres/$matiereId',
          },
        );
    return [
      for (final c in cours.expand((l) => l.requireValue))
        // Matière retirée à l'enseignant ou à la promotion.
        if (noms.containsKey(c.matiereId)) ...[
          (
            source: source(c.id, c.titre, c.matiereId, TypeSource.cours),
            texte: c.contenu,
          ),
          for (final url in c.fichiers)
            (
              source: source(
                  '${c.id}/${UniTrackRepository.nomFichier(url)}',
                  '${c.titre} · ${UniTrackRepository.nomFichier(url)}',
                  c.matiereId,
                  TypeSource.ressource,
                  url: url),
              texte: null,
            ),
        ],
      for (final d in devoirs.requireValue)
        if (noms.containsKey(d.matiereId))
          (
            source: source(d.id, d.titre, d.matiereId, TypeSource.devoir),
            texte: d.consigne,
          ),
    ];
  });
});

// ── Lecture des documents ────────────────────────────────────────────────────

enum EtatDocument { lu, scanne, illisible, nonPris }

class DocumentLu {
  final EtatDocument etat;
  final List<String> pages;
  const DocumentLu(this.etat, [this.pages = const []]);
}

/// Télécharge un document de l'établissement. Remplacé dans les tests.
final telechargeurProvider =
    Provider<Future<Uint8List> Function(String chemin)>((ref) {
  final backend = ref.watch(backendProvider);
  return (chemin) => telecharger(backend, chemin);
});

/// Seuls les fichiers déposés dans un établissement sont lus : une adresse
/// arbitraire saisie dans un cours n'est jamais appelée en arrière-plan.
bool estFichierUniTrack(String chemin) =>
    RegExp(r'^institutions/[\w-]+/(cours|devoirs|rendus|messages)/[^/]+/[^/]+$')
        .hasMatch(chemin);

Future<Uint8List> telecharger(Backend backend, String chemin) async {
  if (!estFichierUniTrack(chemin)) {
    throw ArgumentError('Adresse non prise en charge');
  }
  final reponse = await http
      .get(await adresseFichier(backend, chemin))
      .timeout(const Duration(seconds: 60));
  if (reponse.statusCode != 200 ||
      reponse.bodyBytes.length > UniTrackRepository.tailleMaxFichier) {
    throw StateError('Document illisible (${reponse.statusCode})');
  }
  return reponse.bodyBytes;
}

final extracteurProvider = Provider<ExtracteurTexte>((_) => extraireTextePdf);

/// Textes et vecteurs gardés en mémoire pour la session. Rien n'est écrit sur
/// l'appareil : la déconnexion, un changement de compte ou d'établissement vide tout.
class CacheDocuments {
  final documents = <String, DocumentLu>{};
  final vecteurs = <String, Float32List>{};

  /// Oublie ce qui n'est plus accessible.
  void garder(Set<String> urls, Set<String> references) {
    documents.removeWhere((url, _) => !urls.contains(url));
    vecteurs.removeWhere((r, _) => !references.contains(r));
  }

  void vider() {
    documents.clear();
    vecteurs.clear();
  }
}

final cacheDocumentsProvider = Provider<CacheDocuments>((ref) {
  ref.watch(currentUserProvider
      .select((u) => (u.valueOrNull?.uid, u.valueOrNull?.institutionId)));
  final cache = CacheDocuments();
  ref.onDispose(cache.vider);
  return cache;
});

// ── Recherche par le sens (facultative) ──────────────────────────────────────

final modeleE5Provider = Provider<ModeleTelechargeable>((_) => creerModeleE5());

/// Fonctions expérimentales, choisies par l'utilisateur.
typedef Experimental = ({bool sens, bool assistant, bool redaction});

class ExperimentalNotifier extends Notifier<Experimental> {
  @override
  Experimental build() => (sens: false, assistant: true, redaction: false);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    state = (
      sens: prefs.getBool('ia_sens') ?? false,
      assistant: prefs.getBool('ia_assistant') ?? true,
      redaction: prefs.getBool('ia_redaction') ?? false,
    );
  }

  Future<void> definir({bool? sens, bool? assistant, bool? redaction}) async {
    state = (
      sens: sens ?? state.sens,
      assistant: assistant ?? state.assistant,
      redaction: redaction ?? state.redaction,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ia_sens', state.sens);
    await prefs.setBool('ia_assistant', state.assistant);
    await prefs.setBool('ia_redaction', state.redaction);
  }
}

final experimentalProvider =
    NotifierProvider<ExperimentalNotifier, Experimental>(
        ExperimentalNotifier.new);

/// Avancement du téléchargement du modèle, `null` hors téléchargement.
class InstallationE5 extends Notifier<double?> {
  @override
  double? build() => null;

  Future<void> installer() async {
    if (state != null) return;
    state = 0;
    try {
      await for (final part in ref.read(modeleE5Provider).installer()) {
        state = part;
      }
      await ref.read(experimentalProvider.notifier).definir(sens: true);
    } finally {
      state = null;
      ref.invalidate(e5InstalleProvider);
    }
  }

  Future<void> supprimer() async {
    await ref.read(experimentalProvider.notifier).definir(sens: false);
    await ref.read(modeleE5Provider).supprimer();
    ref.invalidate(e5InstalleProvider);
  }
}

final installationE5Provider =
    NotifierProvider<InstallationE5, double?>(InstallationE5.new);

final e5InstalleProvider =
    FutureProvider<bool>((ref) => ref.watch(modeleE5Provider).estInstalle());

/// Modèle chargé tant qu'un écran de recherche est ouvert. `null` s'il est
/// désactivé, absent ou en échec : la recherche par mots continue.
final encodeurProvider =
    FutureProvider.autoDispose<EncodeurTexte?>((ref) async {
  if (!ref.watch(experimentalProvider.select((e) => e.sens))) return null;
  if (!await ref.watch(e5InstalleProvider.future)) return null;
  try {
    final encodeur = await ref.read(modeleE5Provider).ouvrir();
    ref.onDispose(encodeur.fermer);
    return encodeur;
  } catch (e) {
    debugPrint('Recherche par le sens indisponible : $e');
    return null;
  }
});

// ── Index ────────────────────────────────────────────────────────────────────

class EtatIndex {
  final IndexHybride index;

  /// Fichiers qui n'ont pas pu être indexés, avec la raison.
  final List<(SourceTexte, EtatDocument)> ecartes;

  /// Fichiers encore à lire.
  final int enAttente;

  /// Passages déjà encodés, `null` sans recherche par le sens.
  final int? encodes;

  const EtatIndex(this.index,
      {this.ecartes = const [], this.enAttente = 0, this.encodes});
}

/// Index en mémoire des contenus accessibles, reconstruit à chaque changement.
class IndexNotifier extends AutoDisposeNotifier<AsyncValue<EtatIndex>> {
  int _tour = 0;

  @override
  AsyncValue<EtatIndex> build() {
    final contenus = ref.watch(contenusProvider);
    final cache = ref.watch(cacheDocumentsProvider);
    final encodeur = ref.watch(encodeurProvider).valueOrNull;
    final tour = ++_tour;
    ref.onDispose(() => _tour++);
    return contenus.whenData((liste) {
      final etat = _construire(liste, cache, encodeur != null);
      cache.garder({
        for (final c in liste)
          if (c.source.url case final url?) url,
      }, {
        for (final p in etat.index.lexical.passages) p.reference,
      });
      unawaited(Future(() => _completer(tour, liste, cache, encodeur)));
      return etat;
    });
  }

  EtatIndex _construire(
      List<Contenu> contenus, CacheDocuments cache, bool sens) {
    final passages = <Passage>[];
    final ecartes = <(SourceTexte, EtatDocument)>[];
    var attente = 0;
    for (final (:source, :texte) in contenus) {
      if (texte != null) {
        final extraits = decouper(source, [texte]);
        // Un contenu très court reste trouvable par son titre.
        passages.addAll(
            extraits.isEmpty ? [Passage(source, texte.trim())] : extraits);
        continue;
      }
      final document = cache.documents[source.url];
      if (document == null) {
        attente++;
      } else if (document.etat == EtatDocument.lu) {
        passages.addAll(decouper(source, document.pages, paginee: true));
      } else {
        ecartes.add((source, document.etat));
      }
    }
    final vecteurs = {
      for (final p in passages)
        if (cache.vecteurs[p.reference] case final v?) p: v,
    };
    return EtatIndex(IndexHybride(IndexLexical(passages), vecteurs),
        ecartes: ecartes,
        enAttente: attente,
        encodes: sens ? vecteurs.length : null);
  }

  Future<void> _completer(int tour, List<Contenu> contenus,
      CacheDocuments cache, EncodeurTexte? encodeur) async {
    bool perime() => tour != _tour;
    void publier() =>
        state = AsyncData(_construire(contenus, cache, encodeur != null));

    // Un document à la fois, pour ne pas saturer la mémoire d'un téléphone.
    for (final (source: source, texte: _) in contenus) {
      final url = source.url;
      if (url == null || cache.documents.containsKey(url)) continue;
      if (perime()) return;
      final lu = await _lire(url);
      if (perime()) return;
      cache.documents[url] = lu;
      publier();
    }
    if (encodeur == null) return;
    var nouveaux = 0;
    try {
      for (final p in state.requireValue.index.lexical.passages) {
        if (perime()) return;
        if (cache.vecteurs.containsKey(p.reference)) continue;
        final v = await encodeur.passage(p.contexte);
        if (perime()) return;
        cache.vecteurs[p.reference] = v;
        if (++nouveaux % 20 == 0) publier();
      }
    } catch (e) {
      debugPrint('Encodage interrompu : $e');
    }
    if (nouveaux > 0 && !perime()) publier();
  }

  Future<DocumentLu> _lire(String url) async {
    final extension =
        UniTrackRepository.nomFichier(url).split('.').last.toLowerCase();
    if (!const {'pdf', 'txt', 'md'}.contains(extension)) {
      return const DocumentLu(EtatDocument.nonPris);
    }
    try {
      final octets = await ref.read(telechargeurProvider)(url);
      final pages = extension == 'pdf'
          ? await ref.read(extracteurProvider)(octets)
          : [utf8.decode(octets, allowMalformed: true)];
      return estScanne(pages)
          ? const DocumentLu(EtatDocument.scanne)
          : DocumentLu(EtatDocument.lu, pages);
    } catch (e) {
      debugPrint('Document non indexé : $e');
      return const DocumentLu(EtatDocument.illisible);
    }
  }

  /// Relit les documents en échec, par exemple au retour du réseau.
  void reessayer() {
    ref
        .read(cacheDocumentsProvider)
        .documents
        .removeWhere((_, d) => d.etat == EtatDocument.illisible);
    ref.invalidateSelf();
  }
}

final indexProvider =
    NotifierProvider.autoDispose<IndexNotifier, AsyncValue<EtatIndex>>(
        IndexNotifier.new);

/// Résultats d'une question. Le modèle ne sert que s'il est prêt.
final resultatsRechercheProvider = FutureProvider.autoDispose
    .family<List<ResultatRecherche>, String>((ref, question) async {
  final etat = ref.watch(indexProvider).valueOrNull;
  if (etat == null || question.trim().isEmpty) return const [];
  final encodeur = ref.watch(encodeurProvider).valueOrNull;
  Float32List? vecteur;
  if (encodeur != null && etat.index.vecteurs.isNotEmpty) {
    try {
      vecteur = await encodeur.question(question);
    } catch (e) {
      debugPrint('Recherche par mots seulement : $e');
    }
  }
  return etat.index.chercher(question, vecteur: vecteur);
});
