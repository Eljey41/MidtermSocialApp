import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore database layer for upload posts (pattern similar to ChatService singleton).
class UploadDatabaseService {
  UploadDatabaseService._();
  static final UploadDatabaseService instance = UploadDatabaseService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _db.collection('dream_feed_posts');

  Stream<QuerySnapshot<Map<String, dynamic>>> myPostsStream(String uid) {
    return _posts.where('userId', isEqualTo: uid).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> communityPostsStream() {
    return _posts.orderBy('createdAt', descending: true).limit(80).snapshots();
  }

  Future<void> createPost({
    required String postId,
    required String userId,
    required String authorName,
    required String imageUrl,
    String title = '',
  }) async {
    await _posts.doc(postId).set({
      'userId': userId,
      'authorName': authorName,
      'imageUrl': imageUrl,
      'title': title,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
