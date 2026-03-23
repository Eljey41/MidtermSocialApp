import 'dart:math';

import '../models/dream_feed_pin.dart';

/// DreamFeed: random Picsum images; titles stay as set here (e.g. Dream inspiration 1).
class DreamFeedService {
  Future<DreamFeedLoadResult> loadPins() async {
    return DreamFeedLoadResult(
      pins: _randomPins(),
      errorMessage: null,
    );
  }

  List<DreamFeedPin> _randomPins() {
    final rnd = Random();
    final batch =
        DateTime.now().microsecondsSinceEpoch ^ rnd.nextInt(0x7fffffff);
    final ids = List<int>.generate(1000, (i) => i + 1)..shuffle(rnd);
    return List.generate(24, (i) {
      final id = 'dream_${batch}_$i';
      final picId = ids[i];
      return DreamFeedPin(
        id: id,
        title: 'Dream inspiration ${i + 1}',
        imageUrl: 'https://picsum.photos/id/$picId/400/600',
        link: 'https://picsum.photos/id/$picId/',
      );
    });
  }
}
