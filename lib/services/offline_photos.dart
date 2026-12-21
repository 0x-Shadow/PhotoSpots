import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/spot.dart';

/// Stores the cover of each saved spot for use without a connection.
class OfflinePhotos {
  static Directory? _directory;
  static final Set<String> _available = {};
  static final Set<String> _downloading = {};
  static const _maxBytes = 24 * 1024 * 1024;

  static Future<void> initialize({Directory? directory}) async {
    if (kIsWeb || _directory != null) return;
    try {
      final support = directory ?? await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/saved_photos');
      await dir.create(recursive: true);
      _available.addAll(
        dir
            .listSync()
            .whereType<File>()
            .map((file) => file.uri.pathSegments.last)
            .where((name) => !name.endsWith('.part')),
      );
      _directory = dir;
    } catch (_) {
      // Offline metadata remains available if file storage cannot be opened.
    }
  }

  static String _key(String url) => sha256.convert(url.codeUnits).toString();

  static File? fileFor(String url) {
    final dir = _directory;
    final key = _key(url);
    if (dir == null || !_available.contains(key)) return null;
    return File('${dir.path}/$key');
  }

  static ImageProvider<Object> provider(SpotPhoto photo) {
    if (photo.bytes != null) return MemoryImage(photo.bytes!);
    final file = fileFor(photo.url);
    return file == null ? NetworkImage(photo.url) : FileImage(file);
  }

  static Future<void> download(SpotPhoto photo, {http.Client? client}) async {
    if (photo.bytes != null) return;
    await initialize();
    final dir = _directory;
    final uri = Uri.tryParse(photo.url);
    if (dir == null || uri == null || uri.scheme != 'https') return;
    final key = _key(photo.url);
    if (_available.contains(key) || !_downloading.add(key)) return;
    final httpClient = client ?? http.Client();
    final part = File('${dir.path}/$key.part');
    try {
      final response = await httpClient
          .send(http.Request('GET', uri))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 ||
          (response.contentLength ?? 0) > _maxBytes) {
        return;
      }
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 20),
      )) {
        if (bytes.length + chunk.length > _maxBytes) return;
        bytes.addAll(chunk);
      }
      if (bytes.isEmpty) return;
      await part.writeAsBytes(bytes, flush: true);
      await part.rename('${dir.path}/$key');
      _available.add(key);
    } catch (_) {
      // Retry the next time the saved library is loaded.
    } finally {
      if (client == null) httpClient.close();
      _downloading.remove(key);
      try {
        if (await part.exists()) await part.delete();
      } catch (_) {}
    }
  }

  static Future<void> remove(String url) async {
    final file = fileFor(url);
    if (file == null) return;
    _available.remove(_key(url));
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
