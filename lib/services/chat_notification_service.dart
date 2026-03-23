import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// In-app notification rows: `users/{uid}/notifications/{chatId}` (doc id = same as `chats/{chatId}`).
class ChatNotificationService {
  ChatNotificationService._();
  static final ChatNotificationService instance = ChatNotificationService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Recipient gets a row when someone sends them a message (merge keeps `pinned` if set).
  Future<void> notifyIncomingMessage({
    required String recipientUid,
    required String senderUid,
    required String senderName,
    required String preview,
    required String chatId,
  }) async {
    if (recipientUid == senderUid) return;
    await _db
        .collection('users')
        .doc(recipientUid)
        .collection('notifications')
        .doc(chatId)
        .set(
      {
        'type': 'chat',
        'peerId': senderUid,
        'peerName': senderName,
        'preview': preview,
        'read': false,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Count chat notifications where [read] is not true (for badge).
  static int unreadCountFromSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    var n = 0;
    for (final d in snap.docs) {
      final data = d.data();
      if (data['type'] == 'chat' && data['read'] != true) n++;
    }
    return n;
  }

  Future<void> markNotificationRead(String chatId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(chatId)
        .set({'read': true}, SetOptions(merge: true));
  }

  Future<void> markAllNotificationsRead() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final snap = await _db.collection('users').doc(uid).collection('notifications').get();
    if (snap.docs.isEmpty) return;
    var batch = _db.batch();
    var n = 0;
    for (final d in snap.docs) {
      if (d.data()['read'] == true) continue;
      batch.set(d.reference, {'read': true}, SetOptions(merge: true));
      n++;
      if (n >= 450) {
        await batch.commit();
        batch = _db.batch();
        n = 0;
      }
    }
    if (n > 0) await batch.commit();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> myNotificationsStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Stream<QuerySnapshot<Map<String, dynamic>>>.empty();
    }
    return _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .snapshots();
  }

  Future<void> setPinned(String chatId, bool pinned) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(chatId)
        .set({'pinned': pinned}, SetOptions(merge: true));
  }

  Future<void> deleteNotification(String chatId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .doc(chatId)
        .delete();
  }

  static int compareNotifications(
    QueryDocumentSnapshot<Map<String, dynamic>> a,
    QueryDocumentSnapshot<Map<String, dynamic>> b,
  ) {
    final ap = a.data()['pinned'] == true;
    final bp = b.data()['pinned'] == true;
    if (ap != bp) return ap ? -1 : 1;
    final ta = a.data()['updatedAt'] as Timestamp?;
    final tb = b.data()['updatedAt'] as Timestamp?;
    if (ta == null && tb == null) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return tb.compareTo(ta);
  }

  static String formatRelativeTime(Timestamp? t) {
    if (t == null) return '';
    final d = t.toDate();
    final now = DateTime.now();
    final diff = now.difference(d);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${d.month}/${d.day}';
  }
}
