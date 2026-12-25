import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/l10n/langue.dart';
import '../../../core/providers/donnees_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/fichiers.dart';
import '../../../core/widgets/note_widgets.dart';
import '../../../core/widgets/ui.dart';
import '../../../models/message_model.dart';
import '../../../models/salle_chat_model.dart';
import '../../../services/auth_service.dart';
import '../../../services/unitrack_repository.dart';
import '../../auth/providers/session_provider.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String salleId;
  const ChatRoomScreen({super.key, required this.salleId});

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  static const _longueurMax = 2000;

  final _ctrl = TextEditingController();
  Future<void>? _ouverture;
  bool _envoiFichier = false;

  void _envoyer({String? texte, Map<String, dynamic>? fichier}) {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;
    final message = MessageModel(
      id: '',
      salleId: widget.salleId,
      auteurId: user.uid,
      auteurNom: user.nomComplet,
      texte: texte,
      fichier: fichier,
      epingle: false,
      envoieAt: DateTime.now(),
    );
    // Le message s'affiche aussitôt ; Firestore l'envoie, ou le garde jusqu'au
    // retour du réseau. Seul un refus du serveur est à signaler.
    ref.read(repositoryProvider).envoyerMessage(message).catchError((Object e) {
      if (!mounted) return;
      afficherMessage(context, messageErreur(e), erreur: true);
      if (texte != null && _ctrl.text.isEmpty) _ctrl.text = texte;
    });
  }

  void _envoyerTexte() {
    final texte = _ctrl.text.trim();
    if (texte.isEmpty) return;
    _ctrl.clear();
    _envoyer(texte: texte);
  }

  Future<void> _joindre() async {
    if (_envoiFichier) return;
    final choix = await choisirFichier(context);
    final uid = ref.read(currentUserProvider).valueOrNull?.uid;
    if (choix == null || uid == null || !mounted) return;
    setState(() => _envoiFichier = true);
    try {
      final url = await ref.read(repositoryProvider).envoyerFichier(
          dossier: 'messages',
          uid: uid,
          octets: choix.octets,
          nom: choix.nom,
          salleId: widget.salleId);
      if (mounted) _envoyer(fichier: {'nom': choix.nom, 'url': url});
    } catch (e) {
      if (mounted) afficherMessage(context, messageErreur(e), erreur: true);
    } finally {
      if (mounted) setState(() => _envoiFichier = false);
    }
  }

  void _infos(SalleChatModel salle) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(salle.nom),
        content: Text(t(
            'Discussion ouverte aux étudiants de {promo}.\n\n'
            'Les 200 derniers messages sont affichés.',
            {'promo': '${salle.filiere} ${salle.niveau}'})),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t('Fermer'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final salles = ref.watch(sallesProvider);
    final salle =
        salles.valueOrNull?.where((s) => s.id == widget.salleId).firstOrNull;
    if (salle != null) {
      _ouverture ??= ref.read(repositoryProvider).ouvrirSalle(salle);
    }
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(accueil: AppRoutes.chatList),
        title: Text(salle?.nom ?? t('Discussion'),
            style: const TextStyle(fontSize: 17)),
        actions: [
          if (salle != null)
            IconButton(
              tooltip: t('Informations'),
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: () => _infos(salle),
            ),
        ],
      ),
      body: salle == null
          ? VueAsync(
              valeur: salles,
              reessayer: () => ref.invalidate(mesSallesProvider),
              contenu: (_) => EtatVide(
                icone: Icons.search_off_rounded,
                titre: t('Discussion introuvable'),
              ),
            )
          : FutureBuilder(
              future: _ouverture,
              builder: (context, etat) {
                if (etat.hasError) {
                  return EtatVide(
                    icone: Icons.cloud_off_rounded,
                    titre: t('Discussion indisponible'),
                    message: messageErreur(etat.error!),
                    action: OutlinedButton(
                      onPressed: () => setState(() => _ouverture = null),
                      child: Text(t('Réessayer')),
                    ),
                  );
                }
                if (etat.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                return Column(
                  children: [
                    Expanded(child: _Messages(widget.salleId)),
                    _saisie(context),
                  ],
                );
              },
            ),
    );
  }

  Widget _saisie(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          border: Border(top: BorderSide(color: context.borderColor)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _envoiFichier
                    ? Padding(
                        padding: const EdgeInsets.all(14),
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: t('Envoi du fichier'))),
                      )
                    : IconButton(
                        tooltip: t('Joindre un fichier'),
                        icon: Icon(Icons.attach_file_rounded,
                            color: context.textSecondaryColor),
                        onPressed: _joindre,
                      ),
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: _longueurMax,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: t('Écrire un message…'),
                      counterText: '',
                      fillColor: context.bgColor,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  tooltip: t('Envoyer'),
                  style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(46, 46)),
                  icon: const Icon(Icons.send_rounded, size: 20),
                  onPressed: _envoyerTexte,
                ),
              ],
            ),
          ),
        ),
      );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }
}

class _Messages extends ConsumerWidget {
  final String salleId;
  const _Messages(this.salleId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserProvider).valueOrNull?.uid;
    ref.listen(messagesProvider(salleId), (_, etat) {
      if (uid == null || (etat.valueOrNull?.isEmpty ?? true)) return;
      ref.read(repositoryProvider).marquerSalleLue(uid, salleId).ignore();
    });
    return VueAsync(
      valeur: ref.watch(messagesProvider(salleId)),
      reessayer: () => ref.invalidate(messagesProvider(salleId)),
      contenu: (messages) => messages.isEmpty
          ? EtatVide(
              icone: Icons.forum_rounded,
              titre: t('Aucun message'),
              message: t('Lancez la discussion !'),
            )
          // Liste inversée : le plus récent reste visible, même clavier ouvert.
          : ListView.builder(
              reverse: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: messages.length,
              itemBuilder: (_, i) {
                final m = messages[i];
                final precedent =
                    i + 1 < messages.length ? messages[i + 1] : null;
                return _Bulle(
                  message: m,
                  moi: m.auteurId == uid,
                  afficherNom: precedent?.auteurId != m.auteurId,
                );
              },
            ),
    );
  }
}

class _Bulle extends StatelessWidget {
  final MessageModel message;
  final bool moi, afficherNom;
  const _Bulle(
      {required this.message, required this.moi, required this.afficherNom});

  @override
  Widget build(BuildContext context) {
    final nom =
        message.auteurNom.isEmpty ? t('Utilisateur') : message.auteurNom;
    final encre = moi ? Colors.white : context.textPrimaryColor;
    final url = message.fichier?['url']?.toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment:
            moi ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!moi && afficherNom)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                  start: 38, bottom: 3, top: 4),
              child: Text(nom,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondaryColor)),
            ),
          Row(
            mainAxisAlignment:
                moi ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!moi)
                SizedBox(
                    width: 36,
                    child: afficherNom
                        ? Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Avatar(nom, rayon: 14))
                        : null),
              Flexible(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 480),
                  margin: EdgeInsetsDirectional.only(
                      start: moi ? 48 : 0, end: moi ? 0 : 32),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: moi ? context.accentDegrade : null,
                    color: moi ? null : context.surfaceColor,
                    borderRadius: BorderRadiusDirectional.only(
                      topStart: const Radius.circular(18),
                      topEnd: const Radius.circular(18),
                      bottomStart: Radius.circular(moi ? 18 : 4),
                      bottomEnd: Radius.circular(moi ? 4 : 18),
                    ),
                    border: moi ? null : Border.all(color: context.borderColor),
                  ),
                  child: url == null
                      ? TexteLibre(message.texte ?? '',
                          style: TextStyle(fontSize: 15, color: encre))
                      : InkWell(
                          onTap: () => ouvrirFichier(context, url),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.attach_file_rounded,
                                  size: 18, color: encre),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                    message.fichier?['nom']?.toString() ??
                                        UniTrackRepository.nomFichier(url),
                                    style: TextStyle(
                                        fontSize: 14,
                                        color: encre,
                                        decoration: TextDecoration.underline,
                                        decorationColor: encre)),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(start: moi ? 0 : 38, top: 3),
            child: Text(
                '${dateMessage(message.envoieAt)}'
                '${joursEntre(aLHeureLocale(message.envoieAt), aLHeureLocale(DateTime.now())) == 0 ? '' : ' ${heure(message.envoieAt)}'}',
                style: TextStyle(fontSize: 11, color: context.textHintColor)),
          ),
        ],
      ),
    );
  }
}
