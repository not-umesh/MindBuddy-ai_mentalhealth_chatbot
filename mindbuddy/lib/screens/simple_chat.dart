import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'dart:ui';
import '../services/backend_service.dart';
import '../services/supabase_service.dart';

class SimpleChatScreen extends StatefulWidget {
  const SimpleChatScreen({super.key});

  @override
  State<SimpleChatScreen> createState() => _SimpleChatScreenState();
}

class _SimpleChatScreenState extends State<SimpleChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  String? _currentChatId;
  bool _isLoading = false;
  List<Map<String, dynamic>> _chats = [];
  bool _loadingChats = false;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  Future<void> _initializeChat() async {
    final user = firebase_auth.FirebaseAuth.instance.currentUser;
    if (user != null) {
      // Try to load existing chats; open most recent if exists, else create new
      await _loadChats();
      if (_chats.isNotEmpty) {
        // Find the most recently updated chat
        final mostRecentChat = _chats.first;
        await _openChat(mostRecentChat['id'] as String);
      } else {
        _currentChatId = await SupabaseService.createChat(user.uid);
      }
    }
  }

  Future<void> _loadChats() async {
    final user = firebase_auth.FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() {
      _loadingChats = true;
    });
    final chats = await SupabaseService.getUserChats(user.uid);
    setState(() {
      _chats = chats;
      _loadingChats = false;
    });
  }

  Future<void> _openChat(String chatId) async {
    setState(() {
      _currentChatId = chatId;
      _messages.clear();
      _isLoading = true;
    });
    final msgs = await SupabaseService.getChatMessages(chatId);
    setState(() {
      for (final m in msgs) {
        _messages.add({'role': m['role'], 'content': m['content']});
      }
      _isLoading = false;
    });
  }

  Future<void> _newChat() async {
    final user = firebase_auth.FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final newId = await SupabaseService.createChat(user.uid);
    await _loadChats();
    await _openChat(newId);
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final userMessage = _messageController.text.trim();
    _messageController.clear();

    setState(() {
      _messages.add({'role': 'user', 'content': userMessage});
      _isLoading = true;
    });

    try {
      // Save user message to database
      if (_currentChatId != null) {
        await SupabaseService.addMessage(
          chatId: _currentChatId!,
          role: 'user',
          content: userMessage,
        );
        // If this is the first message of the chat, set a helpful title
        if (_messages.where((m) => m['role'] == 'user').length == 1) {
          final title = userMessage.length > 30
              ? '${userMessage.substring(0, 30)}…'
              : userMessage;
          await SupabaseService.updateChatTitle(_currentChatId!, title);
          await _loadChats();
        }
      }

      // Get AI response from backend
      final aiResponse = await BackendService.generateResponse(
        userMessage: userMessage,
        chatHistory: _messages,
        userId: firebase_auth.FirebaseAuth.instance.currentUser?.uid ?? '',
      );

      // Add AI response to UI
      setState(() {
        _messages.add({'role': 'assistant', 'content': aiResponse});
        _isLoading = false;
      });

      // Save AI response to database
      if (_currentChatId != null) {
        await SupabaseService.addMessage(
          chatId: _currentChatId!,
          role: 'assistant',
          content: aiResponse,
        );
      }
    } catch (e) {
      setState(() {
        _messages.add({
          'role': 'assistant',
          'content': BackendService.getFallbackResponse(),
        });
        _isLoading = false;
      });
    }
  }

  // Stress level estimation based on user messages
  int estimateStressLevel(List<String> recentMessages) {
    final stressWords = [
      'depressed',
      'sad',
      'hopeless',
      'tired',
      'worthless',
      'down',
      'hate',
      'useless',
      'cry',
      'anxious',
      'angry',
      'lonely',
      'pain',
      'kill',
      'end',
      'goodbye',
      'stressed',
      'overwhelmed',
      'panic',
      'anxiety',
      'mess',
      'help',
      'fail',
      'dead',
      'done',
    ];
    int score = 0;
    for (final msg in recentMessages) {
      for (final word in stressWords) {
        if (msg.toLowerCase().contains(word)) score++;
      }
    }
    if (score >= 6) return 3; // too high
    if (score >= 3) return 2; // high
    if (score >= 1) return 1; // mid
    return 0; // low
  }

  String getMoodEmoji(int level) {
    switch (level) {
      case 3:
        return '😭';
      case 2:
        return '😟';
      case 1:
        return '😐';
      case 0:
      default:
        return '😊';
    }
  }

  String getMoodLabel(int level) {
    switch (level) {
      case 3:
        return 'Too High';
      case 2:
        return 'High';
      case 1:
        return 'Mid';
      case 0:
      default:
        return 'Low';
    }
  }

  Widget blurGlassCircle(double size, Color color) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background with colorful glassy shapes
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xffc471f5),
                    Color(0xfffa71cd),
                    Color(0xff72c6ef),
                    Color(0xfffad0c4),
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -80,
                    left: -80,
                    child: blurGlassCircle(
                      180,
                      Colors.pinkAccent.withOpacity(0.25),
                    ),
                  ),
                  Positioned(
                    bottom: -100,
                    right: -65,
                    child: blurGlassCircle(
                      220,
                      Colors.blueAccent.withOpacity(0.20),
                    ),
                  ),
                  Positioned(
                    top: 220,
                    right: 40,
                    child: blurGlassCircle(
                      110,
                      Colors.amberAccent.withOpacity(0.22),
                    ),
                  ),
                  Positioned(
                    bottom: 130,
                    left: 10,
                    child: blurGlassCircle(
                      120,
                      Colors.greenAccent.withOpacity(0.18),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Foreground glass app UI
          Positioned.fill(
            child: Column(
              children: [
                // App Bar with Mood Meter
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    color: Colors.white.withOpacity(0.17),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.15),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.20),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF8B5FBF), Color(0xFF6A4C93)],
                          ),
                        ),
                        child: const Icon(
                          Icons.psychology,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'MindBuddy',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          fontSize: 20,
                        ),
                      ),
                      const Spacer(),
                      // Mood Meter
                      Builder(
                        builder: (context) {
                          final lastUserMsgs = _messages
                              .where((m) => m['role'] == 'user')
                              .map((m) => m['content'] as String)
                              .toList()
                              .reversed
                              .take(5)
                              .toList();
                          final moodLevel = estimateStressLevel(lastUserMsgs);
                          return Row(
                            children: [
                              Text(
                                getMoodEmoji(moodLevel),
                                style: const TextStyle(fontSize: 26),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                getMoodLabel(moodLevel),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      // History button
                      IconButton(
                        icon: const Icon(
                          Icons.history_rounded,
                          color: Colors.white70,
                        ),
                        onPressed: _showChatHistorySheet,
                        tooltip: 'Chat history',
                      ),
                      const SizedBox(width: 6),
                      // Logout
                      IconButton(
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: Colors.white70,
                        ),
                        onPressed: () async {
                          await firebase_auth.FirebaseAuth.instance.signOut();
                        },
                      ),
                    ],
                  ),
                ),

                // Messages Container with Glassmorphism
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(25),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.15),
                          Colors.white.withOpacity(0.05),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.3),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 30,
                          offset: const Offset(0, 15),
                        ),
                        BoxShadow(
                          color: Colors.white.withOpacity(0.1),
                          blurRadius: 15,
                          offset: const Offset(0, -8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(25),
                      child: _messages.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline,
                                    size: 80,
                                    color: Colors.white70,
                                  ),
                                  SizedBox(height: 20),
                                  Text(
                                    'Start a conversation with MindBuddy!',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Your AI companion is ready to help',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(20),
                              itemCount:
                                  _messages.length + (_isLoading ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == _messages.length && _isLoading) {
                                  return _buildTypingIndicator();
                                }
                                return _buildMessageBubble(_messages[index]);
                              },
                            ),
                    ),
                  ),
                ),

                // Input Area with Glassmorphism
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withOpacity(0.2),
                        Colors.white.withOpacity(0.1),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.3),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: Colors.white.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: TextField(
                            controller: _messageController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Type your message...',
                              hintStyle: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 16,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 15,
                              ),
                            ),
                            maxLines: null,
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF8B5FBF), Color(0xFF6A4C93)],
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: IconButton(
                          onPressed: _isLoading ? null : _sendMessage,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message) {
    final isUser = message['role'] == 'user';

    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF8B5FBF), Color(0xFF6A4C93)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: const Icon(
                Icons.psychology,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: isUser ? Alignment.topRight : Alignment.topLeft,
                  end: isUser ? Alignment.bottomLeft : Alignment.bottomRight,
                  colors: isUser
                      ? [
                          const Color(0xFF8B5FBF).withOpacity(0.9),
                          const Color(0xFF6A4C93).withOpacity(0.9),
                        ]
                      : [
                          Colors.white.withOpacity(0.2),
                          Colors.white.withOpacity(0.1),
                        ],
                ),
                borderRadius: BorderRadius.circular(25).copyWith(
                  bottomLeft: isUser
                      ? const Radius.circular(25)
                      : const Radius.circular(8),
                  bottomRight: isUser
                      ? const Radius.circular(8)
                      : const Radius.circular(25),
                ),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Colors.white.withOpacity(0.1),
                    blurRadius: 5,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Text(
                message['content'] as String,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 10),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFFFFF), Color(0xFFF0F0F0)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: const Icon(
                Icons.person,
                color: Color(0xFF8B5FBF),
                size: 22,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5FBF), Color(0xFF6A4C93)],
              ),
            ),
            child: const Icon(Icons.psychology, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(
                25,
              ).copyWith(bottomLeft: const Radius.circular(8)),
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white.withOpacity(0.8),
                    strokeWidth: 2,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'MindBuddy is thinking...',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showChatHistorySheet() async {
    await _loadChats();
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.55,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(
                  color: Colors.white.withOpacity(0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 30,
                    offset: const Offset(0, -10),
                  ),
                ],
              ),
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              child: Column(
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        const Text(
                          'Your Sessions',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await _newChat();
                          },
                          icon: const Icon(Icons.add, color: Colors.white),
                          label: const Text(
                            'New',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: _loadingChats
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : _chats.isEmpty
                        ? const Center(
                            child: Text(
                              'No previous chats yet.\nStart a new vibe!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: _chats.length,
                            itemBuilder: (context, index) {
                              final chat = _chats[index];
                              final isActive = chat['id'] == _currentChatId;
                              final updatedAt = (chat['updated_at'] as String?)
                                  ?.replaceAll('T', ' ')
                                  .split('.')
                                  .first;
                              return ListTile(
                                onTap: () async {
                                  Navigator.of(context).pop();
                                  await _openChat(chat['id'] as String);
                                },
                                leading: Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: isActive
                                      ? Colors.amberAccent
                                      : Colors.white,
                                ),
                                title: Text(
                                  (chat['title'] as String?) ?? 'Untitled chat',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                                subtitle: updatedAt == null
                                    ? null
                                    : Text(
                                        updatedAt,
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.7),
                                          fontSize: 11,
                                        ),
                                      ),
                                trailing: isActive
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withOpacity(
                                              0.4,
                                            ),
                                          ),
                                        ),
                                        child: const Text(
                                          'current',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                          ),
                                        ),
                                      )
                                    : IconButton(
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: Colors.white.withOpacity(0.6),
                                        ),
                                        onPressed: () async {
                                          final confirm = await showDialog<bool>(
                                            context: context,
                                            builder: (ctx) => AlertDialog(
                                              title: const Text('Delete?'),
                                              content: const Text(
                                                'Remove this chat permanently?',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.of(
                                                    ctx,
                                                  ).pop(false),
                                                  child: const Text('No'),
                                                ),
                                                TextButton(
                                                  onPressed: () => Navigator.of(
                                                    ctx,
                                                  ).pop(true),
                                                  child: const Text('Yes'),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirm == true) {
                                            await SupabaseService.deleteChat(
                                              chat['id'] as String,
                                            );
                                            await _loadChats();
                                            if (_currentChatId == chat['id']) {
                                              await _newChat();
                                            }
                                            if (context.mounted) {
                                              Navigator.of(context).pop();
                                              _showChatHistorySheet();
                                            }
                                          }
                                        },
                                      ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
