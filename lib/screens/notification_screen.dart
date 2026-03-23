import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/chat_notification_service.dart';

class NotificationScreen extends StatelessWidget {
  final Future<void> Function(String peerId, String peerName) onOpenChat;

  const NotificationScreen({
    super.key,
    required this.onOpenChat,
  });

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) {
      return const Center(child: Text('Mag-sign in para makita ang notifications.'));
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: ChatNotificationService.instance.myNotificationsStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Hindi ma-load ang notifications.\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
          snapshot.data?.docs ?? [],
        )..sort(ChatNotificationService.compareNotifications);

        final chatDocs = docs.where((d) => d.data()['type'] == 'chat').toList();

        if (chatDocs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Walang notifications pa.\n'
                'Lalabas dito kapag may nag-message sa iyo sa DreamChat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, height: 1.4),
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: chatDocs.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final doc = chatDocs[index];
            final data = doc.data();
            final chatId = doc.id;
            final peerId = data['peerId'] as String? ?? '';
            final peerName = (data['peerName'] as String?)?.trim().isNotEmpty == true
                ? data['peerName'] as String
                : 'User';
            final preview = (data['preview'] as String?) ?? '';
            final pinned = data['pinned'] == true;
            final isUnread = data['read'] != true;
            final updatedAt = data['updatedAt'] as Timestamp?;
            final timeStr = ChatNotificationService.formatRelativeTime(updatedAt);

            return Dismissible(
              key: Key('notif_$chatId'),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Colors.red.shade400,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.delete_outline, color: Colors.white),
              ),
              confirmDismiss: (_) async {
                await ChatNotificationService.instance.deleteNotification(chatId);
                return true;
              },
              child: Material(
                color: pinned ? const Color(0xFFE8F0F6) : Colors.white,
                child: InkWell(
                  onTap: () async {
                    if (peerId.isEmpty) return;
                    await ChatNotificationService.instance.markNotificationRead(chatId);
                    await onOpenChat(peerId, peerName);
                  },
                  onLongPress: () {
                    showModalBottomSheet<void>(
                      context: context,
                      builder: (ctx) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
                              title: Text(pinned ? 'Unpin' : 'Pin sa taas'),
                              onTap: () async {
                                Navigator.pop(ctx);
                                await ChatNotificationService.instance
                                    .setPinned(chatId, !pinned);
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.delete_outline, color: Colors.red),
                              title: const Text('Delete', style: TextStyle(color: Colors.red)),
                              onTap: () async {
                                Navigator.pop(ctx);
                                await ChatNotificationService.instance
                                    .deleteNotification(chatId);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: const Color(0xFF527DA3),
                          child: Icon(
                            pinned ? Icons.push_pin : Icons.chat_bubble_outline,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (isUnread)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 6, top: 6),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF527DA3),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      peerName,
                                      style: TextStyle(
                                        fontWeight: isUnread ? FontWeight.w800 : FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    timeStr,
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                preview,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade800,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
