import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/formulaire.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/salle_chat_model.dart';
import '../../auth/providers/session_provider.dart';

(IconData, Color, String) apparenceSalle(TypeSalle type) => switch (type) {
      TypeSalle.promo => (
          Icons.group_rounded,
          AppColors.primary,
          t('Promotion')
        ),
      TypeSalle.matiere => (
          Icons.book_rounded,
          AppColors.success,
          t('Matière')
        ),
      TypeSalle.groupeRevision => (
          Icons.people_rounded,
          AppColors.secondary,
          t('Groupe de révision')
        ),
    };

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen>
    with SoumissionMixin {
  TypeSalle? _filtre;
  bool _recherche = false;
  String _texte = '';

  Future<void> _creerGroupe() async {
    final nom = await showDialog<String>(
        context: context, builder: (_) => const _DialogueGroupe());
    final promo = ref.read(promoProvider);
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    if (nom == null || promo == null || uid == null || !mounted) return;
    await soumettre(
      () => ref.read(repositoryProvider).creerGroupe(nom, promo, uid),
      succes: t('Groupe créé'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(accueil: AppRoutes.dashboardEtudiant),
        title: _recherche
            ? TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _texte = v),
                decoration: InputDecoration(
                    hintText: t('Rechercher une conversation'), isDense: true),
              )
            : Text(t('Messages')),
        actions: [
          IconButton(
            tooltip: _recherche ? t('Fermer la recherche') : t('Rechercher'),
            icon: Icon(_recherche ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () => setState(() {
              _recherche = !_recherche;
              _texte = '';
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: envoi ? null : _creerGroupe,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.group_add_rounded),
        label: Text(t('Groupe')),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ChoixPastilles<TypeSalle?>(
              options: [
                (null, t('Tous')),
                (TypeSalle.promo, t('Promo')),
                (TypeSalle.matiere, t('Matières')),
                (TypeSalle.groupeRevision, t('Révision')),
              ],
              valeur: _filtre,
              onChange: (v) => setState(() => _filtre = v),
            ),
          ),
          Expanded(
            child: VueAsync(
              valeur: ref.watch(sallesProvider),
              reessayer: () => ref.invalidate(mesSallesProvider),
              contenu: _liste,
            ),
          ),
        ],
      ),
    );
  }

  Widget _liste(List<SalleChatModel> toutes) {
    final cherche = _texte.trim().toLowerCase();
    final salles = [
      for (final s in toutes)
        if ((_filtre == null || s.type == _filtre) &&
            s.nom.toLowerCase().contains(cherche))
          s,
    ];
    if (salles.isEmpty) {
      return EtatVide(
        icone: Icons.chat_bubble_outline_rounded,
        titre: cherche.isEmpty ? t('Aucune conversation') : t('Aucun résultat'),
        message: cherche.isEmpty && _filtre == TypeSalle.groupeRevision
            ? t('Créez un groupe avec le bouton ci-dessous.')
            : null,
      );
    }
    final uid = ref.watch(currentUserProvider).valueOrNull?.uid;
    final lues = ref.watch(sallesLuesProvider).valueOrNull ?? const {};
    final marges = margesPage(context, haut: 0);
    return ListView(
      // La dernière conversation ne doit pas rester sous le bouton flottant.
      padding: marges.copyWith(bottom: marges.bottom + 72),
      children: [
        for (final s in salles)
          _CarteSalle(salle: s, nonLue: salleNonLue(s, uid, lues)),
      ],
    );
  }
}

class _CarteSalle extends StatelessWidget {
  final SalleChatModel salle;
  final bool nonLue;
  const _CarteSalle({required this.salle, required this.nonLue});

  @override
  Widget build(BuildContext context) {
    final (icone, couleur, _) = apparenceSalle(salle.type);
    return Carte(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      bordure: nonLue ? couleur.withAlpha(110) : null,
      onTap: () => context.ouvrir('/chat/${salle.id}'),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
                gradient: degrade(couleur),
                borderRadius: BorderRadius.circular(14)),
            child: Icon(icone, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(salle.nom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: nonLue ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 14,
                        color: context.textPrimaryColor)),
                const SizedBox(height: 3),
                Text(salle.dernierMessage ?? t('Aucun message'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            nonLue ? FontWeight.w600 : FontWeight.normal,
                        color: nonLue
                            ? context.textPrimaryColor
                            : context.textSecondaryColor)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (salle.dernierMessageAt != null)
                Text(dateMessage(salle.dernierMessageAt!),
                    style:
                        TextStyle(fontSize: 11, color: context.textHintColor)),
              if (nonLue) ...[
                const SizedBox(height: 6),
                Semantics(
                  label: t('Non lu'),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration:
                        BoxDecoration(color: couleur, shape: BoxShape.circle),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogueGroupe extends StatefulWidget {
  const _DialogueGroupe();

  @override
  State<_DialogueGroupe> createState() => _DialogueGroupeState();
}

class _DialogueGroupeState extends State<_DialogueGroupe> {
  final _cle = GlobalKey<FormState>();
  final _nom = TextEditingController();

  void _valider() {
    if (_cle.currentState!.validate()) Navigator.pop(context, _nom.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(t('Nouveau groupe de révision')),
        content: Form(
          key: _cle,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('Il sera ouvert à toute votre promotion.')),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nom,
                autofocus: true,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: t('Nom du groupe')),
                validator: Valider.requis,
                onFieldSubmitted: (_) => _valider(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Annuler'))),
          FilledButton(onPressed: _valider, child: Text(t('Créer'))),
        ],
      );

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }
}
