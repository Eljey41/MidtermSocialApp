import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:image_picker/image_picker.dart';

import '../models/dream_feed_pin.dart';
import 'upload_database_service.dart';

class DreamFeedPostService {
  DreamFeedPostService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    FirebaseStorage? storage,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _storage = storage ?? FirebaseStorage.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMyPostsRaw(String uid) {
    return UploadDatabaseService.instance.myPostsStream(uid);
  }

  static List<DreamFeedPin> mapMyPostsSnapshot(QuerySnapshot<Map<String, dynamic>>? snap) {
    if (snap == null) return [];
    final docs = snap.docs.toList();
    docs.sort((a, b) {
      final ta = a.data()['createdAt'];
      final tb = b.data()['createdAt'];
      if (ta is Timestamp && tb is Timestamp) return tb.compareTo(ta);
      return 0;
    });
    return docs.map((d) {
      final data = d.data();
      final author = (data['authorName'] as String?)?.trim() ?? 'User';
      final title = (data['title'] as String?)?.trim() ?? '';
      final imageUrl = (data['imageUrl'] as String?) ?? '';
      return DreamFeedPin(
        id: 'community_${d.id}',
        title: title.isNotEmpty ? title : '$author · post',
        imageUrl: imageUrl,
        link: imageUrl.isNotEmpty ? imageUrl : 'https://',
      );
    }).toList();
  }

  Future<String?> uploadPostFromPicker({String? caption}) async {
    if (_auth.currentUser == null) return 'Sign in.';
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 88);
    if (file == null) return null;
    return uploadPostFromXFile(file, caption: caption);
  }

  Future<String?> uploadPostFromXFile(XFile file, {String? caption}) async {
    final user = _auth.currentUser;
    if (user == null) return 'Mag-sign in muna.';

    try {
      final docRef = _firestore.collection('dream_feed_posts').doc();
      final ext = _imageExt(file);
      final contentType = _contentTypeForExt(ext);
      final path = 'dream_feed_uploads/${user.uid}/${docRef.id}$ext';
      final ref = _storage.ref().child(path);

      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        await ref.putData(bytes, SettableMetadata(contentType: contentType));
      } else {
        await ref.putFile(File(file.path), SettableMetadata(contentType: contentType));
      }

      final url = await ref.getDownloadURL();
      var authorName = user.displayName?.trim() ?? '';
      if (authorName.isEmpty) authorName = user.email?.split('@').first ?? 'User';

      await UploadDatabaseService.instance.createPost(
        postId: docRef.id,
        userId: user.uid,
        authorName: authorName,
        imageUrl: url,
        title: caption?.trim() ?? '',
      );
      return '';
    } on FirebaseException catch (e) {
      debugPrint('DreamFeed upload FirebaseException: ${e.code} ${e.message}');
      if (e.code == 'permission-denied') return 'Permission denied. Ayusin ang Firestore/Storage rules.';
      return 'Firebase (${e.code}): ${e.message ?? e.code}';
    } catch (e, st) {
      debugPrint('DreamFeed upload error: $e\n$st');
      return e.toString();
    }
  }

  static String _imageExt(XFile file) {
    final name = file.name.toLowerCase();
    if (name.endsWith('.png')) return '.png';
    if (name.endsWith('.webp')) return '.webp';
    if (name.endsWith('.gif')) return '.gif';
    if (name.endsWith('.jpeg') || name.endsWith('.jpg')) return '.jpg';
    return '.jpg';
  }

  static String _contentTypeForExt(String ext) {
    switch (ext) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  Future<String?> uploadPostFromLink(String rawUrl, {String? caption}) async {
    final user = _auth.currentUser;
    if (user == null) return 'Mag-sign in muna.';

    final normalized = rawUrl.trim();
    final uri = Uri.tryParse(normalized);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return 'Invalid link. Gumamit ng valid http/https image URL.';
    }

    final pathLower = uri.path.toLowerCase();
    final hasImageExt = pathLower.endsWith('.jpg') ||
        pathLower.endsWith('.jpeg') ||
        pathLower.endsWith('.png') ||
        pathLower.endsWith('.webp') ||
        pathLower.endsWith('.gif');
    if (!hasImageExt) {
      return 'Image link lang ang puwede (.jpg, .jpeg, .png, .webp, .gif).';
    }

    try {
      final postId = _firestore.collection('dream_feed_posts').doc().id;
      var authorName = user.displayName?.trim() ?? '';
      if (authorName.isEmpty) authorName = user.email?.split('@').first ?? 'User';

      await UploadDatabaseService.instance.createPost(
        postId: postId,
        userId: user.uid,
        authorName: authorName,
        imageUrl: normalized,
        title: caption?.trim() ?? '',
      );
      return '';
    } on FirebaseException catch (e) {
      debugPrint('DreamFeed link upload FirebaseException: ${e.code} ${e.message}');
      if (e.code == 'permission-denied') return 'Permission denied. Ayusin ang Firestore rules.';
      return 'Firebase (${e.code}): ${e.message ?? e.code}';
    } catch (e) {
      return e.toString();
    }
  }
}
