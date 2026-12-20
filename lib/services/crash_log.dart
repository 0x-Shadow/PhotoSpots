import 'package:flutter/foundation.dart';

/// Keeps the last few errors on the device so a person can copy them into a
/// support mail. No account, no network, no third-party crash service.
class CrashLog {
  CrashLog._();

  static const _capacity = 20;
  static final List<String> _entries = [];
  static bool _installed = false;

  /// Hooks both the Flutter framework errors and the platform zone errors.
  /// Safe to call more than once.
  static void install() {
    if (_installed) return;
    _installed = true;

    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      add('${details.exceptionAsString()}\n${details.context ?? ''}');
      previous?.call(details);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      add('$error');
      return false;
    };
  }

  static void add(String message) {
    final firstLine = message
        .split('\n')
        .firstWhere((line) => line.trim().isNotEmpty, orElse: () => message)
        .trim();
    if (firstLine.isEmpty) return;
    final stamp = DateTime.now().toIso8601String().substring(0, 19);
    _entries.add('$stamp  $firstLine');
    if (_entries.length > _capacity) _entries.removeAt(0);
  }

  static bool get isEmpty => _entries.isEmpty;

  static int get count => _entries.length;

  /// A copyable report: app version is added by the caller.
  static String report({required String version}) {
    final header = 'PhotoSpot $version · ${DateTime.now()}';
    if (_entries.isEmpty) return '$header\nNo errors recorded.';
    return '$header\n\n${_entries.reversed.join('\n')}';
  }

  @visibleForTesting
  static void clear() => _entries.clear();
}
