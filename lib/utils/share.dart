import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Shares an ordered photo walk: numbered stops, their light, and one map
/// link per stop. Falls back to the clipboard when no share sheet exists.
Future<void> shareWalk(
  BuildContext context, {
  required String title,
  required List<({String name, double lat, double lng, String? bestTime})>
  stops,
}) async {
  if (stops.isEmpty) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final buffer = StringBuffer('$title\n');
  for (var i = 0; i < stops.length; i++) {
    final stop = stops[i];
    buffer.write('${i + 1}. ${stop.name}');
    if (stop.bestTime != null && stop.bestTime!.isNotEmpty) {
      buffer.write(' · ${stop.bestTime}');
    }
    buffer.write('\nhttps://www.google.com/maps/search/?api=1&query='
        '${stop.lat},${stop.lng}\n');
  }
  final text = buffer.toString().trim();
  var shared = false;
  try {
    await SharePlus.instance.share(ShareParams(text: text));
    shared = true;
  } catch (_) {
    // Fall through to the clipboard.
  }
  if (!shared) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger?.showSnackBar(
      const SnackBar(content: Text('Walk copied to the clipboard.')),
    );
  }
}

/// Shares a spot's exact location through the native share sheet.
///
/// The link opens the coordinates in Google Maps; if the platform share sheet
/// is unavailable the link is copied instead so the action still succeeds.
Future<void> shareLocationLink(
  BuildContext context, {
  required double lat,
  required double lng,
  required String title,
}) async {
  final uri = Uri.parse(
    'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
  );
  final messenger = ScaffoldMessenger.maybeOf(context);
  final text = title == 'My location'
      ? 'My location: $lat, $lng'
      : '$title — $lat, $lng';
  var shared = false;
  try {
    await SharePlus.instance.share(ShareParams(text: text, uri: uri));
    shared = true;
  } catch (_) {
    // Fall through to the clipboard.
  }
  if (!shared) {
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      messenger?.showSnackBar(
        const SnackBar(content: Text('Link copied.')),
      );
    } catch (_) {
      messenger?.showSnackBar(
        SnackBar(content: SelectableText(uri.toString())),
      );
    }
  }
}
