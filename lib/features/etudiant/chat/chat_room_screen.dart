import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String salleId;
  const ChatRoomScreen({super.key, required this.salleId});

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  final _messages = [
    {'auteur': 'Dr. Benali', 'texte': 'Bonjour à tous, le cours de mercredi est maintenu.', 'heure': '09:05', 'isMe': false},
    {'auteur': 'Moi', 'texte': 'Merci pour l\'info !', 'heure': '09:07', 'isMe': true},
    {'auteur': 'Sara M.', 'texte': 'Est-ce qu\'on doit préparer quelque chose ?', 'heure': '09:10', 'isMe': false},
    {'auteur': 'Dr. Benali', 'texte': 'Oui, relisez le chapitre 4 sur les arbres binaires.', 'heure': '09:12', 'isMe': false},
    {'auteur': 'Moi', 'texte': 'D\'accord, je vais le faire ce soir.', 'heure': '09:15', 'isMe': true},
    {'auteur': 'Karim L.', 'texte': 'Quelqu\'un a le PDF du cours 3 ?', 'heure': '10:02', 'isMe': false},
    {'auteur': 'Moi', 'texte': 'Je t\'envoie ça !', 'heure': '10:05', 'isMe': true},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Algorithmique – TD', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text('${_messages.length} participants', style: TextStyle(fontSize: 11, color: context.textSecondaryColor)),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => context.go(AppRoutes.chatList),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.info_outline_rounded), onPressed: () {}),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: _messages.length,
              itemBuilder: (context, i) {
                final m = _messages[i];
                final isMe = m['isMe'] as bool;
                final showName = !isMe && (i == 0 || (_messages[i - 1]['auteur'] != m['auteur']));

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      if (showName)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, bottom: 3),
                          child: Text(m['auteur'] as String,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.textSecondaryColor)),
                        ),
                      Row(
                        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!isMe) ...[
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: AppColors.primary.withAlpha(20),
                              child: Text((m['auteur'] as String)[0], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                gradient: isMe ? AppColors.primaryGradient : null,
                                color: isMe ? null : context.surfaceColor,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                                  bottomRight: Radius.circular(isMe ? 4 : 16),
                                ),
                                border: isMe ? null : Border.all(color: context.borderColor),
                              ),
                              child: Text(
                                m['texte'] as String,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: isMe ? Colors.white : context.textPrimaryColor,
                                ),
                              ),
                            ),
                          ),
                          if (isMe) ...[
                            const SizedBox(width: 6),
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: AppColors.primaryLight,
                              child: const Text('M', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                            ),
                          ],
                        ],
                      ),
                      Padding(
                        padding: EdgeInsets.only(
                          left: isMe ? 0 : 36,
                          right: isMe ? 36 : 0,
                          top: 3,
                        ),
                        child: Text(m['heure'] as String, style: TextStyle(fontSize: 10, color: context.textHintColor)),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Barre de saisie
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              border: Border(top: BorderSide(color: context.borderColor)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.attach_file_rounded, color: AppColors.textSecondary),
                    onPressed: () {},
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      decoration: InputDecoration(
                        hintText: 'Écrire un message…',
                        hintStyle: const TextStyle(color: AppColors.textHint),
                        filled: true,
                        fillColor: context.bgColor,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                      minLines: 1,
                      maxLines: 4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _send,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _send() {
    if (_ctrl.text.trim().isEmpty) return;
    setState(() {
      _messages.add({'auteur': 'Moi', 'texte': _ctrl.text.trim(), 'heure': _now(), 'isMe': true});
      _ctrl.clear();
    });
    Future.delayed(const Duration(milliseconds: 100), () {
      _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  String _now() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }
}
