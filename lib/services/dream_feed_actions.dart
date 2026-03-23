import 'package:share_plus/share_plus.dart';

import '../models/dream_feed_pin.dart';
import 'dream_feed_download_impl.dart' if (dart.library.html) 'dream_feed_download_web.dart';

/// Saves image to gallery (mobile), Downloads folder (desktop), or browser download (web).
Future<String?> downloadPinImageToGallery(DreamFeedPin pin) => downloadPinImageImpl(pin);

Future<void> sharePinLink(DreamFeedPin pin) async {
  final uri = Uri.tryParse(pin.link);
  if (uri != null && uri.hasScheme) {
    await SharePlus.instance.share(
      ShareParams(uri: uri, title: pin.title),
    );
  } else if (pin.link.isNotEmpty) {
    await SharePlus.instance.share(
      ShareParams(text: pin.link, subject: pin.title),
    );
  }
}
