import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/providers/session_provider.dart';
import '../../models/fiche.dart';
import '../constants/app_colors.dart';
import '../l10n/langue.dart';
import '../providers/donnees_providers.dart';
import '../providers/firebase_providers.dart';
import '../widgets/liste_donnees.dart';
import '../widgets/ui.dart';
import 'depot_listes.dart';
import 'requete_liste.dart';

export 'requete_liste.dart';

final depotListesProvider = Provider((ref) {
  final depot = ref.watch(repositoryProvider);
  return DepotListes(ref.watch(firestoreProvider),
      institutionId: depot.institutionId, campus: depot.campus);
});

/// Aucune lecture sans session ni établissement ouvert.
final _pretProvider = Provider.autoDispose((ref) =>
    ref.watch(currentUserProvider.select((u) => u.valueOrNull != null)) &&
    ref.watch(institutionIdProvider).isNotEmpty);

typedef DemandePage = ({
  RequeteListe requete,
  DocumentSnapshot? apres,
  int parPage
});

final pageListeProvider = StreamProvider.autoDispose
    .family<PageDossiers, DemandePage>((ref, d) => ref.watch(_pretProvider)
        ? ref
            .watch(depotListesProvider)
            .page(d.requete, apres: d.apres, parPage: d.parPage)
        : Stream.value((fiches: const <Fiche>[], suite: null)));

/// Les premiers dossiers d'une liste, pour un tableau de bord.
ProviderListenable<AsyncValue<List<Fiche>>> premiersDossiers(
        RequeteListe requete,
        [int nombre = 3]) =>
    pageListeProvider((requete: requete, apres: null, parPage: nombre))
        .select((v) => v.whenData((p) => p.fiches));

final totalListeProvider = FutureProvider.autoDispose.family<int, RequeteListe>(
    (ref, r) => ref.watch(_pretProvider)
        ? ref.watch(depotListesProvider).total(r)
        : Future.value(0));

final sommeListeProvider = FutureProvider.autoDispose
    .family<int, ({RequeteListe requete, String champ})>((ref, d) =>
        ref.watch(_pretProvider)
            ? ref.watch(depotListesProvider).somme(d.requete, d.champ)
            : Future.value(0));

/// Texte cherché dans une liste. Jamais enregistré : il peut contenir le nom
/// d'une personne.
final rechercheListeProvider =
    StateProvider.autoDispose.family<String, String>((ref, cle) => '');

/// Filtre appliqué par le serveur. Le champ `roles` désigne le rôle d'un
/// membre.
class FiltreServeur {
  final String champ, label;
  final List<(String, String)> options;

  /// Valeur stockée pour une option.
  final Object Function(String) valeur;
  const FiltreServeur(this.champ, this.label, this.options,
      {this.valeur = _telle});

  static Object _telle(String v) => v;
}

/// Liste d'un établissement : ce qu'elle lit, ses filtres et la clé sous
/// laquelle ils sont retenus. L'écran s'en sert aussi pour exporter ce qui est
/// affiché.
class SourceListe {
  final String cle;
  final RequeteListe base;
  final List<FiltreServeur> filtres;
  const SourceListe(this.cle, this.base, [this.filtres = const []]);

  String _portee(String institution) => '$institution/$cle';

  /// Filtres retenus dont l'option existe toujours.
  Map<FiltreServeur, String> _actifs(Map<String, String> choix) => {
        for (final f in filtres)
          if (f.options.any((o) => o.$1 == choix[f.champ])) f: choix[f.champ]!,
      };

  RequeteListe _requete(Map<String, String> choix, String texte) {
    final actifs = _actifs(choix);
    return RequeteListe(
      base.collection,
      filtres: {
        ...base.filtres,
        for (final e in actifs.entries)
          if (e.key.champ != 'roles') e.key.champ: e.key.valeur(e.value),
      },
      role: actifs.entries
              .where((e) => e.key.champ == 'roles')
              .map((e) => e.value)
              .firstOrNull ??
          base.role,
      recherche: texte,
    );
  }

  /// Tous les dossiers correspondant à la recherche et aux filtres en cours.
  Future<List<Fiche>> exporter(WidgetRef ref) {
    final portee = _portee(ref.read(institutionIdProvider));
    return ref.read(depotListesProvider).tout(_requete(
        ref.read(filtresProvider(portee)),
        ref.read(rechercheListeProvider(portee))));
  }
}

/// Liste lue page par page sur le serveur, avec recherche et filtres. À placer
/// dans une [PageListe]. Une liste déjà en mémoire utilise [ListeDonnees].
class ListeServeur extends ConsumerStatefulWidget {
  final SourceListe source;
  final Widget Function(BuildContext, Fiche) ligne;
  final List<Widget> entete;
  final Widget vide;
  final int parPage;
  final bool sousBarre;

  const ListeServeur({
    super.key,
    required this.source,
    required this.ligne,
    required this.vide,
    this.entete = const [],
    this.parPage = 25,
    this.sousBarre = true,
  });

  @override
  ConsumerState<ListeServeur> createState() => _ListeServeurState();
}

class _ListeServeurState extends ConsumerState<ListeServeur> {
  final _defilement = ScrollController();
  final _champ = TextEditingController();
  Timer? _frappe;

  /// Curseur de chaque page déjà ouverte ; la première n'en a pas.
  List<DocumentSnapshot?> _curseurs = [null];
  RequeteListe? _requete;

  @override
  void dispose() {
    _frappe?.cancel();
    _champ.dispose();
    _defilement.dispose();
    super.dispose();
  }

  void _monter() {
    if (_defilement.hasClients) _defilement.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final portee = source._portee(ref.watch(institutionIdProvider));
    final choix = ref.watch(filtresProvider(portee));
    final texte = ref.watch(rechercheListeProvider(portee));
    final requete = source._requete(choix, texte);
    if (requete != _requete) {
      // Autre question : on repart de la première page.
      _requete = requete;
      _curseurs = [null];
    }
    final actifs = source._actifs(choix);
    final demande = (
      requete: requete,
      apres: _curseurs.last,
      parPage: widget.parPage,
    );
    final page = ref.watch(pageListeProvider(demande));
    // Un dossier arrive ou disparaît : le total est recompté.
    ref.listen(pageListeProvider(demande), (avant, apres) {
      final a = avant?.valueOrNull, b = apres.valueOrNull;
      if (a != null && b != null && !_memes(a.fiches, b.fiches)) {
        ref.invalidate(totalListeProvider(requete));
      }
    });
    final total = ref.watch(totalListeProvider(requete)).valueOrNull;
    final cherche = texte.isNotEmpty || actifs.isNotEmpty;
    final numero = _curseurs.length - 1;
    final fiches = page.valueOrNull?.fiches ?? const <Fiche>[];
    final suite = page.valueOrNull?.suite;
    final rien = page.hasValue && fiches.isEmpty && numero == 0;
    final marges = margesPage(context, sousBarre: widget.sousBarre);
    return CustomScrollView(
      controller: _defilement,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: marges.copyWith(bottom: 12),
          sliver: SliverList.list(children: [
            ...widget.entete,
            if (!rien || cherche) ...[
              if (requete.forme.cherchable)
                TextField(
                  controller: _champ,
                  onChanged: (v) {
                    _frappe?.cancel();
                    _frappe = Timer(const Duration(milliseconds: 300), () {
                      if (!mounted) return;
                      ref.read(rechercheListeProvider(portee).notifier).state =
                          v;
                    });
                  },
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: t('Rechercher'),
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                ),
              if (source.filtres.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in source.filtres)
                    BoutonFiltre(
                      label: f.label,
                      options: f.options,
                      valeur: actifs[f],
                      onChange: (v) => ref
                          .read(filtresProvider(portee).notifier)
                          .definir(f.champ, v),
                    ),
                ]),
              ],
              const SizedBox(height: 10),
              // Sans réseau, le total est inconnu : rien n'est inventé.
              Text(
                  total == null ? '' : tn(total, '{n} élément', '{n} éléments'),
                  style: TextStyle(
                      fontSize: 12, color: context.textSecondaryColor)),
            ],
          ]),
        ),
        if (!page.hasValue)
          SliverToBoxAdapter(
            child: VueAsync(
              valeur: page,
              reessayer: () => ref.invalidate(pageListeProvider(demande)),
              contenu: (_) => const SizedBox.shrink(),
            ),
          )
        else if (rien)
          SliverToBoxAdapter(
            child: !cherche
                ? widget.vide
                : EtatVide(
                    icone: Icons.search_off_rounded,
                    titre: t('Aucun résultat'),
                    message: requete.recherche.isEmpty
                        ? t('Modifiez la recherche ou retirez un filtre.')
                        : t('Cherchez le début d\'un nom, d\'un matricule ou d\'un numéro.')),
          ),
        SliverPadding(
          padding: marges.copyWith(
              top: 0, bottom: numero > 0 || suite != null ? 8 : null),
          sliver: SliverList.separated(
            itemCount: fiches.length,
            itemBuilder: (context, i) => widget.ligne(context, fiches[i]),
            separatorBuilder: (_, __) => const SizedBox(height: 8),
          ),
        ),
        if (numero > 0 || suite != null)
          SliverPadding(
            padding: marges.copyWith(top: 0),
            sliver: SliverToBoxAdapter(
              child: BarrePages(
                page: numero,
                pages: total == null
                    ? null
                    : (total / widget.parPage)
                        .ceil()
                        .clamp(numero + (suite == null ? 1 : 2), 1 << 20),
                precedente: numero == 0
                    ? null
                    : () {
                        setState(() => _curseurs =
                            _curseurs.sublist(0, _curseurs.length - 1));
                        _monter();
                      },
                suivante: suite == null
                    ? null
                    : () {
                        setState(() => _curseurs = [..._curseurs, suite]);
                        _monter();
                      },
              ),
            ),
          ),
      ],
    );
  }

  static bool _memes(List<Fiche> a, List<Fiche> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }
}
