import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/dream_feed_pin.dart';
import '../services/auth_service.dart';
import '../services/dream_feed_actions.dart';
import '../services/dream_feed_saved_service.dart';
import '../services/dream_feed_post_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final DreamFeedSavedService _dreamFeedSavedService = DreamFeedSavedService();
  final DreamFeedPostService _dreamFeedPostService = DreamFeedPostService();
  final TextEditingController _uploadLinkController = TextEditingController();

  @override
  void dispose() {
    _uploadLinkController.dispose();
    super.dispose();
  }

  String _displayName(Map<String, dynamic>? profile, User? user) {
    final n = profile?['name'] as String?;
    if (n != null && n.trim().isNotEmpty) return n.trim();
    if (user?.displayName != null && user!.displayName!.trim().isNotEmpty) {
      return user.displayName!.trim();
    }
    final email = user?.email;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'User';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || (parts.length == 1 && parts[0].isEmpty)) return '?';
    if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[parts.length - 1].substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _authService.userProfileStream(),
      builder: (context, snapshot) {
        final user = _authService.currentUser;
        if (user == null) {
          return Scaffold(
            backgroundColor: const Color(0xFFF1F1F1),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Sign in to view your profile.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 16),
                ),
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Scaffold(
            backgroundColor: Color(0xFFF1F1F1),
            body: Center(child: CircularProgressIndicator(color: Color(0xFF527DA3))),
          );
        }

        final profile = snapshot.data;
        final displayName = _displayName(profile, user);
        final phone = (profile?['phoneNumber'] as String?)?.trim();
        final email = (profile?['email'] as String?)?.trim() ?? user.email ?? '—';
        final mobileText =
            (phone != null && phone.isNotEmpty) ? phone : 'No phone number';
        final bio = (profile?['bio'] as String?)?.trim();
        final bioText = (bio != null && bio.isNotEmpty)
            ? bio
            : 'No bio yet. Add one in Edit Profile.';
        var username = (profile?['username'] as String?)?.trim() ?? '';
        if (username.startsWith('@')) username = username.substring(1);
        final profileColorValue = profile?['profileColor'] as int?;
        final avatarBg = profileColorValue != null ? Color(profileColorValue) : Colors.white24;

        return Scaffold(
          backgroundColor: const Color(0xFFF1F1F1),
          body: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverAppBar(
                  expandedHeight: 300.0,
                  floating: false,
                  pinned: true,
                  backgroundColor: const Color(0xFF527DA3),
                  iconTheme: const IconThemeData(color: Colors.white),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.white),
                      onPressed: () => Navigator.pushNamed(context, '/edit_profile'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert, color: Colors.white),
                      onPressed: () => _showMoreOptions(context, _authService),
                    ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    centerTitle: false,
                    titlePadding: const EdgeInsets.only(left: 72, bottom: 16),
                    title: Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20.0,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF527DA3),
                                Color(0xFF3D5F7A),
                              ],
                            ),
                          ),
                        ),
                        Center(
                          child: CircleAvatar(
                            radius: 56,
                            backgroundColor: avatarBg,
                            child: Text(
                              _initials(displayName),
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black45,
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ];
            },
            body: Column(
              children: [
                Container(
                  color: Colors.white,
                  child: Column(
                    children: [
                      _buildInfoTile(mobileText, 'Mobile', null),
                      const Divider(indent: 72, height: 1),
                      _buildInfoTile(email, 'Email', null),
                      if (username.isNotEmpty) ...[
                        const Divider(indent: 72, height: 1),
                        _buildInfoTile('@$username', 'Username', null),
                      ],
                      const Divider(indent: 72, height: 1),
                      _buildInfoTile(bioText, 'Bio', null),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    color: Colors.white,
                    child: DefaultTabController(
                      length: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const TabBar(
                            labelColor: Color(0xFF527DA3),
                            unselectedLabelColor: Colors.grey,
                            indicatorColor: Color(0xFF527DA3),
                            tabs: [
                              Tab(text: 'Liked'),
                              Tab(text: 'Upload'),
                            ],
                          ),
                          Expanded(
                            child: TabBarView(
                              children: [
                                _buildLikedGrid(),
                                _buildUploadTab(user.uid),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoTile(String title, String subtitle, IconData? icon) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      title: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Colors.grey, fontSize: 14),
      ),
    );
  }

  void _showLikedPinOptions(BuildContext context, DreamFeedPin pin) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.download, size: 22),
              title: const Text('Download image'),
              onTap: () {
                Navigator.pop(ctx);
                _onDownloadLiked(context, pin);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share, size: 22),
              title: const Text('Share link'),
              onTap: () {
                Navigator.pop(ctx);
                _onShareLiked(context, pin);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Future<void> _onDownloadLiked(BuildContext context, DreamFeedPin pin) async {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saving image…')),
    );
    final err = await downloadPinImageToGallery(pin);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Image saved (Downloads folder on PC, gallery on phone)'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _onShareLiked(BuildContext context, DreamFeedPin pin) async {
    try {
      await sharePinLink(pin);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share failed: $e')),
        );
      }
    }
  }

  Widget _buildLikedGrid() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _dreamFeedSavedService.savedLikedStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return Container(
            color: Colors.white,
            child: const Center(
              child: CircularProgressIndicator(color: Color(0xFF527DA3)),
            ),
          );
        }
        final list = snapshot.data ?? [];
        if (list.isEmpty) {
          return _buildEmptyState('Heart posts sa DreamFeed para lumabas dito sa Liked.');
        }
        return Container(
          color: Colors.white,
          child: GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
              childAspectRatio: 1,
            ),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final pin = DreamFeedPin.fromSavedFirestore(list[i]);
              final url = pin.imageUrl;
              return ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (url.isEmpty)
                      ColoredBox(color: Colors.grey.shade300)
                    else
                      Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => ColoredBox(
                          color: Colors.grey.shade300,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.94),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _showLikedPinOptions(context, pin),
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(Icons.more_vert, size: 14, color: Colors.black87),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildUploadTab(String uid) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _uploadLinkController,
                  decoration: InputDecoration(
                    hintText: 'I-paste ang image link (https://...jpg/png)',
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _uploadFromLink,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF527DA3),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Upload link'),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _dreamFeedPostService.watchMyPostsRaw(uid),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _buildEmptyState('Hindi ma-load ang uploads: ${snapshot.error}');
              }
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF527DA3)),
                );
              }

              final list = DreamFeedPostService.mapMyPostsSnapshot(snapshot.data);
              if (list.isEmpty) {
                return _buildEmptyState(
                  'Wala ka pang uploaded photos. Pindutin ang button sa taas.',
                );
              }

              return GridView.builder(
                padding: const EdgeInsets.all(8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: 1,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final pin = list[i];
                  final url = pin.imageUrl;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (url.isEmpty)
                          ColoredBox(color: Colors.grey.shade300)
                        else
                          Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => ColoredBox(
                              color: Colors.grey.shade300,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.94),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _showLikedPinOptions(context, pin),
                              child: const Padding(
                                padding: EdgeInsets.all(2),
                                child: Icon(Icons.more_vert, size: 14, color: Colors.black87),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  Future<void> _uploadFromLink() async {
    final raw = _uploadLinkController.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maglagay muna ng image link.')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ina-upload ang link...')),
    );
    final result = await _dreamFeedPostService.uploadPostFromLink(raw);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (result == null) return;
    if (result.isEmpty) {
      _uploadLinkController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Na-upload na ang image link.'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result)));
    }
  }

  Widget _buildEmptyState(String message) {
    return Container(
      color: Colors.white,
      child: Center(
        child: Text(
          message,
          style: const TextStyle(color: Colors.grey),
        ),
      ),
    );
  }

  void _showMoreOptions(BuildContext context, AuthService authService) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('Settings'),
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamed(context, '/settings');
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout', style: TextStyle(color: Colors.red)),
            onTap: () async {
              await authService.logout();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
              }
            },
          ),
        ],
      ),
    );
  }
}
