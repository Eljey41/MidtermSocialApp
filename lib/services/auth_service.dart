import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Sign in with email and password
  Future<bool> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return true;
    } catch (e) {
      print('Login Error: $e');
      return false;
    }
  }

  // Register with name, email, phone, and password
  Future<bool> register({
    required String name,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    try {
      // Create user in Firebase Auth
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      User? user = result.user;

      if (user != null) {
        await user.updateDisplayName(name);
        // Save additional user info in Firestore
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'name': name,
          'email': email,
          'phoneNumber': phoneNumber,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      
      return true;
    } catch (e) {
      print('Registration Error: $e');
      return false;
    }
  }

  // Sign out
  Future<void> logout() async {
    await _auth.signOut();
  }

  // Get current user
  User? get currentUser => _auth.currentUser;

  /// Live profile from `users/{uid}` (same fields written at registration).
  Stream<Map<String, dynamic>?> userProfileStream() {
    return _auth.authStateChanges().asyncExpand((user) {
      if (user == null) {
        return Stream<Map<String, dynamic>?>.value(null);
      }
      return _firestore
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .map((doc) => doc.data());
    });
  }

  Future<Map<String, dynamic>?> getUserProfileOnce() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _firestore.collection('users').doc(user.uid).get();
    return doc.data();
  }

  /// Merges into `users/{uid}` — name, username, bio, phone, profile color.
  Future<bool> updateUserProfile({
    required String name,
    String username = '',
    String bio = '',
    String phoneNumber = '',
    int? profileColor,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      final Map<String, dynamic> data = {
        'uid': user.uid,
        'name': name,
        'username': username,
        'bio': bio,
        'phoneNumber': phoneNumber,
        if (user.email != null) 'email': user.email,
      };
      if (profileColor != null) {
        data['profileColor'] = profileColor;
      }

      await _firestore.collection('users').doc(user.uid).set(
            data,
            SetOptions(merge: true),
          );

      if (name.isNotEmpty) {
        await user.updateDisplayName(name);
      }
      return true;
    } catch (e) {
      return false;
    }
  }
}
