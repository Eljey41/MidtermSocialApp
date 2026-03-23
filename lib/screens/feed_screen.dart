import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../models/dream_feed_pin.dart';
import '../services/dream_feed_actions.dart';
import '../services/dream_feed_saved_service.dart';
import '../services/dream_feed_service.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final DreamFeedService _feedService = DreamFeedService();
  final DreamFeedSavedService _savedService = DreamFeedSavedService();

  late Future<DreamFeedLoadResult> _pinsFuture;

  @override
  void initState() {
    super.initState();
    _pinsFuture = _feedService.loadPins();
  }

  void _reload() {
    setState(() {
      _pinsFuture = _feedService.loadPins();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F0F0),
      body: FutureBuilder<DreamFeedLoadResult>(
        future: _pinsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ColoredBox(
              color: Color(0xFFF0F0F0),
              child: Center(
                child: CupertinoActivityIndicator(
                  radius: 20,
                  color: Color(0xFF527DA3),
                ),
              ),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _reload,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF527DA3),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final result = snapshot.data!;
          if (result.pins.isEmpty) {
            return RefreshIndicator(
              color: const Color(0xFF527DA3),
              onRefresh: () async {
                final f = _feedService.loadPins();
                setState(() => _pinsFuture = f);
                await f;
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.35,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      result.errorMessage ?? 'No pins to show.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: FilledButton(
                      onPressed: _reload,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF527DA3),
                      ),
                      child: const Text('Retry'),
                    ),
                  ),
                ],
              ),
            );
          }

          return StreamBuilder<Set<String>>(
            stream: _savedService.savedPinIdsStream(),
            builder: (context, savedSnap) {
              final savedIds = savedSnap.data ?? {};
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (result.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                      child: Text(
                        result.errorMessage!,
                        style: TextStyle(fontSize: 10, color: Colors.orange.shade800),
                      ),
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      color: const Color(0xFF527DA3),
                      onRefresh: () async {
                        final f = _feedService.loadPins();
                        setState(() => _pinsFuture = f);
                        await f;
                      },
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final columns = _masonryColumnCount(w);
                          return MasonryGridView.count(
                            padding: const EdgeInsets.fromLTRB(5, 4, 5, 8),
                            crossAxisCount: columns,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 4,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: result.pins.length,
                            itemBuilder: (context, index) {
                              final pin = result.pins[index];
                              final isLiked = savedIds.contains(pin.firestoreSafeId);
                              return DreamFeedPinCard(
                                pin: pin,
                                isLiked: isLiked,
                                onToggleHeart: () => _onToggleHeart(pin, isLiked),
                                onDownload: () => _onDownload(context, pin),
                                onShare: () => _onShare(context, pin),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _onToggleHeart(DreamFeedPin pin, bool currentlyLiked) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in to save posts to your profile Liked.')),
        );
      }
      return;
    }
    await _savedService.setSaved(pin, !currentlyLiked);
  }

  Future<void> _onDownload(BuildContext context, DreamFeedPin pin) async {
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

  Future<void> _onShare(BuildContext context, DreamFeedPin pin) async {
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
}

class DreamFeedPinCard extends StatelessWidget {
  const DreamFeedPinCard({
    super.key,
    required this.pin,
    required this.isLiked,
    required this.onToggleHeart,
    required this.onDownload,
    required this.onShare,
  });

  final DreamFeedPin pin;
  final bool isLiked;
  final VoidCallback onToggleHeart;
  final VoidCallback onDownload;
  final VoidCallback onShare;

  void _showOptions(BuildContext context) {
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
                onDownload();
              },
            ),
            ListTile(
              leading: const Icon(Icons.share, size: 22),
              title: const Text('Share link'),
              onTap: () {
                Navigator.pop(ctx);
                onShare();
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aspect = _pinAspectRatio(pin.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                offset: const Offset(0, 1),
                blurRadius: 2.5,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(
              aspectRatio: aspect,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    pin.imageUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey.shade200,
                        alignment: Alignment.center,
                        child: const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: Color(0xFF527DA3),
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: Colors.grey.shade300,
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined, size: 20),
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
                        onTap: () => _showOptions(context),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(Icons.more_vert, size: 14, color: Colors.black87),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 1, right: 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  pin.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF111111),
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              InkWell(
                onTap: onToggleHeart,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.only(left: 2, top: 0),
                  child: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    size: 16,
                    color: isLiked ? Colors.red : const Color(0xFF767676),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Masonry stagger: mixed tile heights (width/height ratio).
double _pinAspectRatio(String id) {
  final h = id.hashCode.abs();
  const ratios = <double>[0.52, 0.58, 0.62, 0.68, 0.72, 0.78, 0.84, 0.90];
  return ratios[h % ratios.length];
}

/// More columns on wider layouts = denser grid.
int _masonryColumnCount(double width) {
  if (width >= 900) return 6;
  if (width >= 600) return 5;
  if (width >= 400) return 4;
  return 3;
}
