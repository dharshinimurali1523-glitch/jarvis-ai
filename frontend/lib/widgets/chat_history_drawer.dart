import 'package:flutter/material.dart';
import '../models/conversation.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Slide-out chat history drawer (Section 2).
class ChatHistoryDrawer extends StatefulWidget {
  final void Function(String conversationId) onSelectConversation;
  final VoidCallback onNewChat;

  const ChatHistoryDrawer({
    super.key,
    required this.onSelectConversation,
    required this.onNewChat,
  });

  @override
  State<ChatHistoryDrawer> createState() => _ChatHistoryDrawerState();
}

class _ChatHistoryDrawerState extends State<ChatHistoryDrawer> {
  final _api = ApiService();
  late Future<List<ConversationSummary>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ConversationSummary>> _load() async {
    final raw = await _api.getConversations();
    return raw.map((e) => ConversationSummary.fromJson(e)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.deepNavy,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onNewChat();
                },
                icon: const Icon(Icons.add),
                label: const Text('New chat'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
            ),
            const Divider(color: AppColors.glassBorder),
            Expanded(
              child: FutureBuilder<List<ConversationSummary>>(
                future: _future,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.accent),
                    );
                  }
                  final conversations = snapshot.data!;
                  if (conversations.isEmpty) {
                    return const Center(
                      child: Text('No conversations yet', style: TextStyle(color: AppColors.textMutedLight)),
                    );
                  }
                  return ListView.builder(
                    itemCount: conversations.length,
                    itemBuilder: (context, i) {
                      final c = conversations[i];
                      return ListTile(
                        leading: const Icon(Icons.chat_bubble_outline, color: AppColors.textMutedLight),
                        title: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textLight),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onSelectConversation(c.id);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
