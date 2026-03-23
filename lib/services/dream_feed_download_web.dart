// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/dream_feed_pin.dart';

/// Browser: triggers a file download (Save / Downloads folder per browser settings).
Future<String?> downloadPinImageImpl(DreamFeedPin pin) async {
  try {
    final res = await http.get(Uri.parse(pin.imageUrl));
    if (res.statusCode != 200) {
      return 'Could not download the image.';
    }
    final bytes = Uint8List.fromList(res.bodyBytes);
    final ext = _extFromUrl(pin.imageUrl);
    final fileName =
        'dreamfeed_${pin.firestoreSafeId}$ext'.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', fileName)
      ..style.display = 'none';
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);
    return null;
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
