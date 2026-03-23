import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final String? embeddedPeerId;
  final String? embeddedPeerName;

  const ChatScreen({
    super.key,
    this.embeddedPeerId,
    this.embeddedPeerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _markSeenSub;

  String? get _routePeerId {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      return args['peerId'] as String?;
    }
    return null;
  }

  String _routePeerName(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['peerName'] is String) {
      return args['peerName'] as String;
    }
    return 'Chat';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pid = widget.embeddedPeerId ?? _routePeerId;
      if (pid != null && mounted) {
        ChatService.instance.ensureConversation(
          peerId: pid,
          peerName: widget.embeddedPeerName ?? _routePeerName(context),
        );
        _attachMarkSeenListener(pid);
      }
    });
  }

  void _attachMarkSeenListener(String peerId) {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    final cid = ChatService.conversationId(me, peerId);
    _markSeenSub?.cancel();
    _markSeenSub = ChatService.instance.messagesStream(cid).listen((_) {
      ChatService.instance.markChatSeen(cid);
    });
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text;
    if (text.trim().isEmpty) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mag-sign in muna.')),
        );
      }
      return;
    }

    final peerId = widget.embeddedPeerId ?? _routePeerId;
    if (peerId == null) return;

    _messageController.clear();
    await ChatService.instance.sendMessage(
      peerId: peerId,
      peerName: widget.embeddedPeerName ?? _routePeerName(context),
      text: text,
    );
  }

  @override
  void dispose() {
    _markSeenSub?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final peerId = widget.embeddedPeerId ?? _routePeerId;
    final peerName = widget.embeddedPeerName ?? _routePeerName(context);
    final isEmbedded = widget.embeddedPeerId != null;
    final me = FirebaseAuth.instance.currentUser?.uid;

    if (peerId == null || me == null) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !isEmbedded,
          title: const Text('Chat'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Pumili ng kausap mula sa listahan ng chats o maghanap ng user.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final chatId = ChatService.conversationId(me, peerId);

    return Scaffold(
      backgroundColor: const Color(0xFFE7EBF0),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        automaticallyImplyLeading: !isEmbedded,
        iconTheme: const IconThemeData(color: Color(0xFF527DA3)),
        title: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0xFF527DA3),
              child: Icon(Icons.person, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                peerName,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: ChatService.instance.messagesStream(chatId),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text('Error: ${snap.error}'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                  snap.data!.docs,
                )..sort(ChatService.compareMessagesByCreatedAtDesc);
                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'Walang mensahe pa.\nMag-send ng unang message.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final msg = docs[index].data();
                    final text = (msg['text'] as String?) ?? '';
                    final senderId = msg['senderId'] as String?;
                    final isMe = senderId == me;
                    final ts = msg['createdAt'] as Timestamp?;
                    final timeStr = _formatTime(ts);
                    return _buildChatBubble(text, isMe, timeStr);
                  },
                );
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  String _formatTime(Timestamp? t) {
    if (t == null) return '';
    final d = t.toDate();
    final h = d.hour;
    final m = d.minute;
    final ap = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $ap';
  }

  Widget _buildChatBubble(String text, bool isMe, String time) {
    final imageUrl = _firstImageUrl(text);
    final trimmed = text.trim();
    final caption = (imageUrl != null && trimmed != imageUrl)
        ? trimmed.replaceFirst(imageUrl, '').trim()
        : '';
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: EdgeInsets.symmetric(
          horizontal: imageUrl != null ? 8 : 12,
          vertical: imageUrl != null ? 8 : 8,
        ),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFFEFFDDE) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: isMe ? const Radius.circular(12) : Radius.zero,
            bottomRight: isMe ? Radius.zero : const Radius.circular(12),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 2, offset: const Offset(0, 1)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 230,
                    maxHeight: 260,
                    minHeight: 120,
                  ),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.grey.shade300,
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey.shade200,
                        alignment: Alignment.center,
                        child: const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 1.5),
                        ),
                      );
                    },
                  ),
                ),
              ),
            if (caption.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                caption,
                style: const TextStyle(color: Colors.black, fontSize: 15),
              ),
            ],
            if (imageUrl == null)
              Text(
                text,
                style: const TextStyle(color: Colors.black, fontSize: 15),
              ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: const TextStyle(color: Colors.grey, fontSize: 10),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all, size: 14, color: Colors.blue),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _firstImageUrl(String text) {
    final m = RegExp(r'(https?:\/\/[^\s]+)', caseSensitive: false).firstMatch(text);
    if (m == null) return null;
    final raw = m.group(1);
    if (raw == null) return null;
    final url = raw.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) return null;
    final p = uri.path.toLowerCase();
    final isImage = p.endsWith('.jpg') ||
        p.endsWith('.jpeg') ||
        p.endsWith('.png') ||
        p.endsWith('.webp') ||
        p.endsWith('.gif');
    return isImage ? url : null;
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: Colors.white,
      child: Row(
        children: [
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                hintText: 'Message',
                border: InputBorder.none,
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.send,
              color: Color(0xFF527DA3),
            ),
            onPressed: _sendMessage,
          ),
        ],
      ),
    );
  }
}
