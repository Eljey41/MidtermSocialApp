import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/chat_notification_service.dart';
import '../services/chat_service.dart';
import 'feed_screen.dart';
import 'notification_screen.dart';
import 'chat_screen.dart';

/// Picked user from search (Firestore `users` doc id = Auth uid).
class ChatPeer {
  final String uid;
  final String displayName;
  const ChatPeer({required this.uid, required this.displayName});
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  /// Bumps when user taps "DreamFeed" title — new [FeedScreen] loads a fresh feed.
  int _dreamFeedReloadKey = 0;
  String? _selectedChatTitle;
  String? _selectedPeerId;

  void _onItemTapped(int index) {
    if (index == 1) {
      ChatNotificationService.instance.markAllNotificationsRead();
    }
    setState(() {
      if (index == 0) {
        _dreamFeedReloadKey++;
      }
      _selectedIndex = index;
      if (index != 2) {
        _selectedChatTitle = null;
        _selectedPeerId = null;
      }
    });
  }

  /// Badge sa Chats tab kapag may thread na may bagong mensahe (hindi pa “seen”).
  Widget _chatsTabIcon({required bool active, required int unread}) {
    final icon = Icon(
      active ? Icons.chat_bubble : Icons.chat_bubble_outline,
    );
    if (unread <= 0) return icon;
    return Badge(
      backgroundColor: const Color(0xFF527DA3),
      label: Text(
        unread > 9 ? '9+' : '$unread',
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white),
      ),
      child: icon,
    );
  }

  /// Badge count on Notifications tab when may hindi pa nababasang chat notifications.
  Widget _notificationTabIcon({required bool active, required int unread}) {
    final icon = Icon(
      active ? Icons.notifications : Icons.notifications_none,
    );
    if (unread <= 0) return icon;
    return Badge(
      backgroundColor: const Color(0xFFE53935),
      label: Text(
        unread > 9 ? '9+' : '$unread',
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white),
      ),
      child: icon,
    );
  }

  void _showFabMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.group, color: Color(0xFF527DA3)),
                title: const Text('New Group'),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Groups — darating pa lang.')),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat, color: Color(0xFF527DA3)),
                title: const Text('New Chat'),
                onTap: () {
                  Navigator.pop(context);
                  _openUserSearchAndNavigateToChat();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openChatFromNotification(String peerId, String peerName) async {
    await ChatService.instance.ensureConversation(
      peerId: peerId,
      peerName: peerName,
    );
    if (!mounted) return;

    final isLarge = MediaQuery.of(context).size.width > 900;
    if (isLarge) {
      setState(() {
        _selectedIndex = 2;
        _selectedPeerId = peerId;
        _selectedChatTitle = peerName;
      });
    } else {
      setState(() => _selectedIndex = 2);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushNamed(
          context,
          '/chat',
          arguments: <String, String>{
            'peerId': peerId,
            'peerName': peerName,
          },
        );
      });
    }
  }

  Future<void> _openUserSearchAndNavigateToChat() async {
    final picked = await Navigator.push<ChatPeer?>(
      context,
      MaterialPageRoute(builder: (context) => const UserSearchScreen()),
    );

    if (picked == null) return;

    await ChatService.instance.ensureConversation(
      peerId: picked.uid,
      peerName: picked.displayName,
    );

    if (!mounted) return;
    setState(() {
      _selectedPeerId = picked.uid;
      _selectedChatTitle = picked.displayName;
      _selectedIndex = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    bool isLargeScreen = screenWidth > 900;

    String titleText = 'DreamFeed';
    if (_selectedIndex == 1) titleText = 'Notifications';
    if (_selectedIndex == 2) titleText = 'DreamChat';

    Widget body;
    if (_selectedIndex == 0) {
      body = FeedScreen(key: ValueKey(_dreamFeedReloadKey));
    } else if (_selectedIndex == 1) {
      body = NotificationScreen(onOpenChat: _openChatFromNotification);
    } else {
      if (isLargeScreen) {
        body = Row(
          children: [
            SizedBox(
              width: 350,
              child: ChatListContent(
                onChatSelectionChanged: (peerId, displayName) {
                  setState(() {
                    _selectedPeerId = peerId;
                    _selectedChatTitle = displayName;
                  });
                },
                selectedPeerId: _selectedPeerId,
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(
              child: _selectedPeerId != null
                  ? ChatScreen(
                      key: ValueKey(_selectedPeerId),
                      embeddedPeerId: _selectedPeerId,
                      embeddedPeerName: _selectedChatTitle,
                    )
                  : Container(
                      color: const Color(0xFFF0F2F5),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey.shade400),
                            const SizedBox(height: 16),
                            Text(
                              'Select a chat to start messaging',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 18),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        );
      } else {
        body = ChatListContent(
          onChatSelectionChanged: (peerId, displayName) {
            if (peerId != null && displayName != null) {
              Navigator.pushNamed(
                context,
                '/chat',
                arguments: <String, String>{
                  'peerId': peerId,
                  'peerName': displayName,
                },
              );
            }
          },
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: _selectedIndex == 0
            ? Tooltip(
                message: 'Tap to refresh DreamFeed',
                child: InkWell(
                  onTap: () => setState(() {
                    _dreamFeedReloadKey++;
                  }),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      titleText,
                      style: const TextStyle(
                        color: Color(0xFF527DA3),
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              )
            : Text(
                titleText,
                style: const TextStyle(
                  color: Color(0xFF527DA3),
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
        actions: [
          if (_selectedIndex == 0)
            IconButton(
              icon: const Icon(Icons.search, color: Color(0xFF527DA3)),
              onPressed: _openUserSearchAndNavigateToChat,
            ),
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, '/profile'),
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Color(0xFF527DA3),
                child: Icon(Icons.person, size: 20, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: ChatNotificationService.instance.myNotificationsStream(),
        builder: (context, notifSnap) {
          final unreadNotif = notifSnap.hasData
              ? ChatNotificationService.unreadCountFromSnapshot(notifSnap.data!)
              : 0;
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ChatService.instance.myConversationsStream(),
            builder: (context, chatSnap) {
              final uid = FirebaseAuth.instance.currentUser?.uid;
              final unreadChats = chatSnap.hasData && uid != null
                  ? ChatService.unreadChatsCountFromSnapshot(chatSnap.data!, uid)
                  : 0;
              return BottomNavigationBar(
                items: <BottomNavigationBarItem>[
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.grid_view_outlined),
                    activeIcon: Icon(Icons.grid_view),
                    label: 'DreamFeed',
                  ),
                  BottomNavigationBarItem(
                    icon: _notificationTabIcon(active: false, unread: unreadNotif),
                    activeIcon: _notificationTabIcon(active: true, unread: unreadNotif),
                    label: 'Notifications',
                  ),
                  BottomNavigationBarItem(
                    icon: _chatsTabIcon(active: false, unread: unreadChats),
                    activeIcon: _chatsTabIcon(active: true, unread: unreadChats),
                    label: 'Chats',
                  ),
                ],
                currentIndex: _selectedIndex,
                selectedItemColor: const Color(0xFF527DA3),
                unselectedItemColor: Colors.grey,
                showUnselectedLabels: true,
                type: BottomNavigationBarType.fixed,
                onTap: _onItemTapped,
              );
            },
          );
        },
      ),
      floatingActionButton: _selectedIndex == 2 && (!isLargeScreen || _selectedPeerId == null)
          ? FloatingActionButton(
              onPressed: () => _showFabMenu(context),
              child: const Icon(Icons.edit),
            )
          : null,
    );
  }
}

class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Users'),
        backgroundColor: const Color(0xFF527DA3),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Mag-type ng pangalan…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _searchQuery.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Walang lalabas dito hangga\'t hindi ka nagta-type.\n'
                        'Ilagay ang pangalan ng user na gusto mong kausapin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade700, height: 1.4),
                      ),
                    ),
                  )
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance.collection('users').snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return const Center(child: Text('Walang users sa database.'));
                      }

                      final users = snapshot.data!.docs.where((doc) {
                        if (doc.id == myUid) return false;
                        final name = (doc.data()['name'] ?? '').toString().toLowerCase();
                        return name.contains(_searchQuery);
                      }).toList();

                      if (users.isEmpty) {
                        return const Center(child: Text('Walang tumutugmang user.'));
                      }

                      return ListView.builder(
                        itemCount: users.length,
                        itemBuilder: (context, index) {
                          final doc = users[index];
                          final userData = doc.data();
                          final name = (userData['name'] ?? '').toString();
                          final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.blueGrey,
                              child: Text(
                                initial,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            title: Text(name.isEmpty ? 'User' : name),
                            subtitle: Text((userData['email'] ?? '').toString()),
                            onTap: () {
                              Navigator.pop(
                                context,
                                ChatPeer(uid: doc.id, displayName: name.isEmpty ? 'User' : name),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class ChatListContent extends StatefulWidget {
  final void Function(String? peerId, String? displayName) onChatSelectionChanged;
  final String? selectedPeerId;

  const ChatListContent({
    super.key,
    required this.onChatSelectionChanged,
    this.selectedPeerId,
  });

  @override
  State<ChatListContent> createState() => _ChatListContentState();
}

class _ChatListContentState extends State<ChatListContent> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isGroupDoc(Map<String, dynamic> data) => data['isGroup'] == true;

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _applyFilters(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    String myUid,
  ) {
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> it =
        docs.where((d) => !ChatService.isDismissedByMe(d.data(), myUid));

    if (_selectedFilter == 'Groups') {
      it = it.where((d) => _isGroupDoc(d.data()));
    } else if (_selectedFilter == 'Unread') {
      it = it.where((d) => ChatService.isChatUnreadForUser(d.data(), myUid));
    }

    final q = _searchController.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      it = it.where((d) {
        final data = d.data();
        final other = ChatService.otherParticipantId(data, myUid);
        if (other == null) return false;
        final title = ChatService.titleForPeer(data, myUid, other).toLowerCase();
        return title.contains(q);
      });
    }

    return it.toList();
  }

  String _timeLabel(Timestamp? t) {
    if (t == null) return '';
    final d = t.toDate();
    final h = d.hour;
    final m = d.minute;
    final ap = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $ap';
  }

  Future<void> _dismissChat(String chatId) async {
    await ChatService.instance.dismissConversationForMe(chatId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tinanggal sa listahan.')),
      );
    }
  }

  void _showChatOptions(String chatId, String peerId, String title) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.push_pin_outlined),
            title: const Text('Pin Chat'),
            onTap: () => Navigator.pop(ctx),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_off_outlined),
            title: const Text('Mute'),
            onTap: () => Navigator.pop(ctx),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Itago sa listahan', style: TextStyle(color: Colors.red)),
            onTap: () async {
              Navigator.pop(ctx);
              if (widget.selectedPeerId == peerId) {
                widget.onChatSelectionChanged(null, null);
              }
              await _dismissChat(chatId);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) {
      return const Center(child: Text('Mag-sign in para makita ang chats.'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search chats...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.grey.shade100,
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Row(
            children: [
              _buildFilterChip('All'),
              const SizedBox(width: 8),
              _buildFilterChip('Unread'),
              const SizedBox(width: 8),
              _buildFilterChip('Groups'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: ChatService.instance.myConversationsStream(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Hindi ma-load ang chats. Suriin ang Firestore security rules '
                      '(read/write para sa `chats` at `messages` para sa mga participant).\n\n'
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final raw = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                snapshot.data?.docs ?? [],
              )..sort(ChatService.compareChatsByUpdatedAtDesc);
              final filtered = _applyFilters(raw, myUid);

              if (filtered.isEmpty) {
                return const Center(child: Text('Walang chats pa. Maghanap ng user mula sa search!'));
              }

              return ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 80),
                itemBuilder: (context, index) {
                  final doc = filtered[index];
                  final data = doc.data();
                  final chatId = doc.id;
                  final otherId = ChatService.otherParticipantId(data, myUid);
                  if (otherId == null) return const SizedBox.shrink();

                  final title = ChatService.titleForPeer(data, myUid, otherId);
                  final lastText = (data['lastText'] as String?) ?? '';
                  final updatedAt = data['updatedAt'] as Timestamp?;
                  final isSelected = widget.selectedPeerId == otherId;
                  final isGroup = _isGroupDoc(data);
                  final colorIndex = otherId.hashCode.abs() % Colors.primaries.length;
                  final isUnread = ChatService.isChatUnreadForUser(data, myUid);

                  return Dismissible(
                    key: Key('chat_$chatId'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: Colors.red,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (_) async {
                      if (widget.selectedPeerId == otherId) {
                        widget.onChatSelectionChanged(null, null);
                      }
                      await _dismissChat(chatId);
                    },
                    child: InkWell(
                      onTap: () {
                        ChatService.instance.markChatSeen(chatId);
                        widget.onChatSelectionChanged(otherId, title);
                      },
                      onLongPress: () => _showChatOptions(chatId, otherId, title),
                      child: Container(
                        color: isSelected ? const Color(0xFF527DA3).withAlpha(30) : Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: Colors.primaries[colorIndex].withAlpha(80),
                              child: isGroup
                                  ? Icon(Icons.group_outlined, color: Colors.white.withAlpha(230), size: 30)
                                  : Icon(Icons.person_outline, color: Colors.white.withAlpha(230), size: 30),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Row(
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
                                                title,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: isUnread
                                                      ? FontWeight.w800
                                                      : (isSelected ? FontWeight.bold : FontWeight.w600),
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        _timeLabel(updatedAt),
                                        style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lastText.isEmpty ? ' ' : lastText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isUnread ? Colors.black87 : Colors.grey.shade600,
                                      fontWeight: isUnread ? FontWeight.w600 : FontWeight.normal,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label) {
    final isSelected = _selectedFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = label;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF527DA3) : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black87,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
