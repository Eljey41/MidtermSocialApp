import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'chat_notification_service.dart';

/// Direct messages between two registered users: `chats/{chatId}` + `messages` subcollection.
class ChatService {
  ChatService._();
  static final ChatService instance = ChatService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String conversationId(String uidA, String uidB) {
    final u = [uidA, uidB]..sort();
    return '${u[0]}_${u[1]}';
  } 

  String? get _myUid => FirebaseAuth.instance.currentUser?.uid;

  Future<String> _resolveMyDisplayName(String? hint) async {
    if (hint != null && hint.trim().isNotEmpty) return hint.trim();
    final dn = FirebaseAuth.instance.currentUser?.displayName;
    if (dn != null && dn.isNotEmpty) return dn;
    final uid = _myUid;
    if (uid == null) return 'You';
    final doc = await _db.collection('users').doc(uid).get();
    return (doc.data()?['name'] as String?)?.trim() ?? 'You';
  }

  /// Ensures a chat document exists so the thread appears in both users' chat lists.
  Future<void> ensureConversation({
    required String peerId,
    required String peerName,
    String? myDisplayNameHint,
  }) async {
    final me = _myUid;
    if (me == null || peerId == me) return;

    final myName = await _resolveMyDisplayName(myDisplayNameHint);
    final cid = conversationId(me, peerId);
    final ref = _db.collection('chats').doc(cid);
    await ref.set(
      {
        'participants': [me, peerId],
        'memberNames': {
          me: myName,
          peerId: peerName.trim().isEmpty ? 'User' : peerName.trim(),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// No server `orderBy` — avoids needing a composite index on `messages`.
  /// Sort by `createdAt` in [ChatScreen] after each snapshot.
  Stream<QuerySnapshot<Map<String, dynamic>>> messagesStream(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .snapshots();
  }

  static int compareMessagesByCreatedAtDesc(
    QueryDocumentSnapshot<Map<String, dynamic>> a,
    QueryDocumentSnapshot<Map<String, dynamic>> b,
  ) {
    final ca = a.data()['createdAt'] as Timestamp?;
    final cb = b.data()['createdAt'] as Timestamp?;
    if (ca == null && cb == null) return 0;
    if (ca == null) return 1;
    if (cb == null) return -1;
    return cb.compareTo(ca);
  }

  /// No server `orderBy` — avoids Firestore composite index (`arrayContains` + `orderBy`).
  /// Sort by `updatedAt` in the UI after each snapshot.
  Stream<QuerySnapshot<Map<String, dynamic>>> myConversationsStream() {
    final me = _myUid;
    if (me == null) {
      return const Stream<QuerySnapshot<Map<String, dynamic>>>.empty();
    }
    return _db
        .collection('chats')
        .where('participants', arrayContains: me)
        .snapshots();
  }

  static int compareChatsByUpdatedAtDesc(
    QueryDocumentSnapshot<Map<String, dynamic>> a,
    QueryDocumentSnapshot<Map<String, dynamic>> b,
  ) {
    final ta = a.data()['updatedAt'] as Timestamp?;
    final tb = b.data()['updatedAt'] as Timestamp?;
    if (ta == null && tb == null) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return tb.compareTo(ta);
  }

  Future<void> sendMessage({
    required String peerId,
    required String peerName,
    required String text,
    String? myDisplayNameHint,
  }) async {
    final me = _myUid;
    if (me == null || text.trim().isEmpty) return;

    await ensureConversation(
      peerId: peerId,
      peerName: peerName,
      myDisplayNameHint: myDisplayNameHint,
    );

    final myName = await _resolveMyDisplayName(myDisplayNameHint);
    final cid = conversationId(me, peerId);
    final chatRef = _db.collection('chats').doc(cid);
    final msgRef = chatRef.collection('messages').doc();
    final batch = _db.batch();

    batch.set(
      msgRef,
      {
        'senderId': me,
        'text': text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      },
    );

    batch.set(
      chatRef,
      {
        'lastText': text.trim(),
        'lastSenderId': me,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    await batch.commit();

    await ChatNotificationService.instance.notifyIncomingMessage(
      recipientUid: peerId,
      senderUid: me,
      senderName: myName,
      preview: text.trim(),
      chatId: cid,
    );
  }

  Future<void> dismissConversationForMe(String chatId) async {
    final me = _myUid;
    if (me == null) return;
    await _db.collection('chats').doc(chatId).update({
      'dismissedBy': FieldValue.arrayUnion([me]),
    });
  }

  static String? otherParticipantId(Map<String, dynamic> data, String myUid) {
    final raw = data['participants'];
    if (raw is! List) return null;
    for (final e in raw) {
      if (e is String && e != myUid) return e;
    }
    return null;
  }

  static String titleForPeer(Map<String, dynamic> data, String myUid, String peerId) {
    final names = data['memberNames'];
    if (names is Map) {
      final n = names[peerId];
      if (n is String && n.isNotEmpty) return n;
    }
    return 'User';
  }

  static bool isDismissedByMe(Map<String, dynamic> data, String myUid) {
    final d = data['dismissedBy'];
    if (d is! List) return false;
    return d.contains(myUid);
  }

  /// True kung may bagong mensahe mula sa ka-chat na hindi pa nabuksan / na-mark na basa.
  static bool isChatUnreadForUser(Map<String, dynamic> data, String myUid) {
    final lastSender = data['lastSenderId'] as String?;
    if (lastSender == null || lastSender == myUid) return false;
    final updated = data['updatedAt'] as Timestamp?;
    if (updated == null) return false;
    final lastSeen = data['lastSeenBy'];
    Timestamp? mySeen;
    if (lastSeen is Map) {
      final raw = lastSeen[myUid];
      if (raw is Timestamp) mySeen = raw;
    }
    if (mySeen == null) return true;
    return updated.compareTo(mySeen) > 0;
  }

  static int unreadChatsCountFromSnapshot(
    QuerySnapshot<Map<String, dynamic>> snap,
    String myUid,
  ) {
    var n = 0;
    for (final d in snap.docs) {
      final data = d.data();
      if (isDismissedByMe(data, myUid)) continue;
      if (isChatUnreadForUser(data, myUid)) n++;
    }
    return n;
  }

  /// Itinatak ang thread na nabasa na (para sa badge at listahan).
  Future<void> markChatSeen(String chatId) async {
    final me = _myUid;
    if (me == null) return;
    try {
      await _db.collection('chats').doc(chatId).update({
        'lastSeenBy.$me': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Walang doc o rules — ignore
    }
  }
}
