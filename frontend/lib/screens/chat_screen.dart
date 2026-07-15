import 'package:flutter/material.dart';
import '../models/message.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/message_bubble.dart';
import '../widgets/typing_indicator.dart';
import 'settings_screen.dart';
import 'voice_screen.dart';
import 'memory_screen.dart';
import 'image_screen.dart';
import 'file_screen.dart';
import '../widgets/chat_history_drawer.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<ChatMessage> _messages = [];
  String? _conversationId;
  bool _isWaitingForFirstToken = false;
  bool _agentMode = false; // Section 6/22: toggles tool-enabled agent chat
  int _idCounter = 0;

  String _newId() => 'local-${_idCounter++}';

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    final userMessage = ChatMessage(id: _newId(), role: MessageRole.user, content: text);
    setState(() {
      _messages.add(userMessage);
      _isWaitingForFirstToken = true;
      _inputController.clear();
    });
    _scrollToBottom();

    if (_agentMode) {
      await _sendAgentMessage(text);
      return;
    }

    ChatMessage? assistantMessage;

    try {
      final stream = _api.sendMessageStream(
        message: text,
        conversationId: _conversationId,
        onHeaders: (headers) {
          _conversationId ??= headers['x-conversation-id'];
          final candidate = headers['x-memory-candidate'];
          if (candidate != null && candidate.isNotEmpty) {
            // Ask for consent AFTER the reply finishes rendering, not mid-stream.
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted) showMemoryConsentDialog(context, candidate);
            });
          }
        },
      );
      await for (final chunk in stream) {
        if (assistantMessage == null) {
          assistantMessage = ChatMessage(id: _newId(), role: MessageRole.assistant, content: '');
          setState(() {
            _isWaitingForFirstToken = false;
            _messages.add(assistantMessage!);
          });
        }
        setState(() => assistantMessage!.content += chunk);
        _scrollToBottom();
      }
    } catch (e) {
      setState(() {
        _isWaitingForFirstToken = false;
        _messages.add(
          ChatMessage(
            id: _newId(),
            role: MessageRole.assistant,
            content: "Hmm, that didn't go through. Please check your connection and try again.",
          ),
        );
      });
    }
  }

  Future<void> _sendAgentMessage(String text) async {
    try {
      final result = await _api.sendAgentMessage(message: text, conversationId: _conversationId);
      _conversationId ??= result['conversation_id'] as String?;
      setState(() {
        _isWaitingForFirstToken = false;
        _messages.add(
          ChatMessage(id: _newId(), role: MessageRole.assistant, content: result['reply'] as String),
        );
      });
    } catch (e) {
      setState(() {
        _isWaitingForFirstToken = false;
        _messages.add(
          ChatMessage(
            id: _newId(),
            role: MessageRole.assistant,
            content: "The agent couldn't complete that request. Please try again.",
          ),
        );
      });
    }
    _scrollToBottom();
  }

  Future<void> _loadConversation(String conversationId) async {
    setState(() {
      _messages.clear();
      _conversationId = conversationId;
    });
    try {
      final raw = await _api.getMessages(conversationId);
      setState(() {
        _messages.addAll(raw.map((m) => ChatMessage.fromJson(m)));
      });
      _scrollToBottom();
    } catch (_) {
      // Friendly failure, per Section 20 — conversation just stays empty.
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      drawer: ChatHistoryDrawer(
        onNewChat: () => setState(() {
          _messages.clear();
          _conversationId = null;
        }),
        onSelectConversation: _loadConversation,
      ),
      appBar: AppBar(
        title: const Text('JARVIS AI'),
        actions: [
          Row(
            children: [
              const Text('Agent', style: TextStyle(fontSize: 12, color: AppColors.textMutedLight)),
              Switch(
                value: _agentMode,
                activeColor: AppColors.accent,
                onChanged: (v) => setState(() => _agentMode = v),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.description_outlined),
            tooltip: 'File AI',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const FileScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.image_outlined),
            tooltip: 'Image AI',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ImageScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 56), // clear the transparent app bar
              Expanded(
                child: _messages.isEmpty
                    ? _EmptyState()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        itemCount: _messages.length + (_isWaitingForFirstToken ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _messages.length) {
                            return const TypingIndicator();
                          }
                          return MessageBubble(message: _messages[index]);
                        },
                      ),
              ),
              _buildInputBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: glassDecoration(radius: AppRadius.pill),
        child: Row(
          children: [
            // Voice button (Section 4 / 12) — opens the dedicated voice screen.
            IconButton(
              icon: const Icon(Icons.mic_none_rounded, color: AppColors.textLight),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => VoiceScreen(conversationId: _conversationId),
                    fullscreenDialog: true,
                  ),
                );
              },
            ),
            Expanded(
              child: TextField(
                controller: _inputController,
                style: const TextStyle(color: AppColors.textLight),
                decoration: const InputDecoration(
                  hintText: 'Message JARVIS…',
                  hintStyle: TextStyle(color: AppColors.textMutedLight),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _sendMessage(),
                textInputAction: TextInputAction.send,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.arrow_upward_rounded, color: AppColors.accent),
              onPressed: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome, color: AppColors.accent, size: 40),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Hey, I\'m JARVIS.\nAsk me anything.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textLight.withOpacity(0.85),
                fontSize: 18,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
