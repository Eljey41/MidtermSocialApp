class DreamFeedPin {
  DreamFeedPin({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.link,
  });

  /// From `users/{uid}/dream_feed_saved` document data.
  factory DreamFeedPin.fromSavedFirestore(Map<String, dynamic> data) {
    final rawId = (data['pinId'] as String?)?.trim();
    return DreamFeedPin(
      id: (rawId != null && rawId.isNotEmpty) ? rawId : 'saved',
      title: (data['title'] as String?) ?? '',
      imageUrl: (data['imageUrl'] as String?) ?? '',
      link: (data['link'] as String?) ?? '',
    );
  }

  final String id;
  final String title;
  final String imageUrl;

  /// Share / open link for this item.
  final String link;

  /// Firestore document id must not contain `/`.
  String get firestoreSafeId => id.replaceAll('/', '_');
}

class DreamFeedLoadResult {
  DreamFeedLoadResult({
    required this.pins,
    this.errorMessage,
  });

  final List<DreamFeedPin> pins;
  final String? errorMessage;
}
