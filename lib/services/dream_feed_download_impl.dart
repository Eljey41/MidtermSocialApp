import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/dream_feed_pin.dart';

/// Mobile: gallery. Desktop (Windows/macOS/Linux): user's Downloads folder.
Future<String?> downloadPinImageImpl(DreamFeedPin pin) async {
  try {
    final res = await http.get(Uri.parse(pin.imageUrl));
    if (res.statusCode != 200) {
      return 'Could not download the image.';
    }
    final bytes = res.bodyBytes;
    final ext = _extFromUrl(pin.imageUrl);
    final baseName = _sanitizeFileName('dreamfeed_${pin.firestoreSafeId}');
    final fileName = '$baseName$ext';

    if (Platform.isAndroid || Platform.isIOS) {
      final hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        final granted = await Gal.requestAccess(toAlbum: true);
        if (!granted) {
          return 'Photo library access was denied.';
        }
      }
      await Gal.putImageBytes(
        Uint8List.fromList(bytes),
        name: baseName,
      );
      return null;
    }

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final dir = await getDownloadsDirectory();
      if (dir == null) {
        return 'Could not access your Downloads folder.';
      }
      var path = p.join(dir.path, fileName);
      path = await _uniquePathIfExists(path);
      await File(path).writeAsBytes(bytes);
      return null;
    }

    return 'Download is not supported on this device.';
  } catch (e) {
    return e.toString();
  }
}

String _extFromUrl(String url) {
  final u = url.toLowerCase();
  if (u.contains('.png')) return '.png';
  if (u.contains('.webp')) return '.webp';
  if (u.contains('.gif')) return '.gif';
  return '.jpg';
}

String _sanitizeFileName(String name) {
  return name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
}

Future<String> _uniquePathIfExists(String path) async {
  if (!await File(path).exists()) return path;
  final dir = p.dirname(path);
  final base = p.basenameWithoutExtension(path);
  final ext = p.extension(path);
  for (var i = 1; i < 1000; i++) {
    final next = p.join(dir, '${base}_$i$ext');
    if (!await File(next).exists()) return next;
  }
  return path;
}
