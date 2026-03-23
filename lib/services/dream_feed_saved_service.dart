import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/dream_feed_pin.dart';

/// Persists hearted DreamFeed items under `users/{uid}/dream_feed_saved/{pinDocId}`.
/// Firestore rules must allow the signed-in user to read/write their own subcollection.
class DreamFeedSavedService {
  DreamFeedSavedService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _col(String uid) {
    return _firestore.collection('users').doc(uid).collection('dream_feed_saved');
  }

  Stream<Set<String>> savedPinIdsStream() {
    return _auth.authStateChanges().asyncExpand((user) {
      if (user == null) {
        return Stream<Set<String>>.value(<String>{});
      }
      return _col(user.uid).snapshots().map(
            (s) => s.docs.map((d) => d.id).toSet(),
          );
    });
  }

  /// Liked DreamFeed pins for the profile grid.
  Stream<List<Map<String, dynamic>>> savedLikedStream() {
    return _auth.authStateChanges().asyncExpand((user) {
      if (user == null) {
        return Stream<List<Map<String, dynamic>>>.value([]);
      }
      return _col(user.uid)
          .orderBy('savedAt', descending: true)
          .snapshots()
          .map((s) => s.docs.map((d) => d.data()).toList());
    });
  }

  Future<bool> isSaved(String firestoreSafeId) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final snap = await _col(user.uid).doc(firestoreSafeId).get();
    return snap.exists;
  }

  Future<void> setSaved(DreamFeedPin pin, bool saved) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final ref = _col(user.uid).doc(pin.firestoreSafeId);
    if (saved) {
      await ref.set({
        'pinId': pin.id,
        'title': pin.title,
        'imageUrl': pin.imageUrl,
        'link': pin.link,
        'savedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }
}
