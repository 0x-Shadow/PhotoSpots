import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Personal planning data stays on this device, including for guests.
class SpotLibrary extends ChangeNotifier {
  static const _key = 'spot_library_v1';
  final Map<String, Set<String>> _lists = {};
  final Set<String> _visited = {};
  final Map<String, DateTime> _reminders = {};
  final List<({String spotId, DateTime time})> _inbox = [];
  bool _loaded = false;

  bool get loaded => _loaded;
  List<String> get listNames => List.unmodifiable(_lists.keys);
  Set<String> idsIn(String name) => Set.unmodifiable(_lists[name] ?? {});
  bool visited(String id) => _visited.contains(id);
  int get visitedCount => _visited.length;
  DateTime? reminder(String id) => _reminders[id];
  Set<String> get reminderIds => Set.unmodifiable(_reminders.keys);
  List<({String spotId, DateTime time})> get inbox => List.unmodifiable(_inbox);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in (data['lists'] as Map? ?? {}).entries) {
          _lists[entry.key as String] = (entry.value as List)
              .cast<String>()
              .toSet();
        }
        _visited.addAll((data['visited'] as List? ?? []).cast<String>());
        for (final entry in (data['reminders'] as Map? ?? {}).entries) {
          final time = DateTime.tryParse(entry.value.toString());
          if (time != null) _reminders[entry.key as String] = time;
        }
        for (final item in data['inbox'] as List? ?? []) {
          final time = DateTime.tryParse(item['time'].toString());
          if (time != null) {
            _inbox.add((spotId: item['spotId'] as String, time: time));
          }
        }
      }
    } catch (_) {
      // An unreadable local snapshot can be replaced by the next edit.
    }
    _loaded = true;
    collectDue();
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'lists': {for (final e in _lists.entries) e.key: e.value.toList()},
          'visited': _visited.toList(),
          'reminders': {
            for (final e in _reminders.entries)
              e.key: e.value.toIso8601String(),
          },
          'inbox': [
            for (final e in _inbox)
              {'spotId': e.spotId, 'time': e.time.toIso8601String()},
          ],
        }),
      );
    } catch (_) {
      // The current session remains usable when storage is unavailable.
    }
  }

  Future<bool> createList(String name) async {
    final clean = name.trim();
    if (clean.isEmpty ||
        clean.length > 40 ||
        _lists.keys.any((n) => n.toLowerCase() == clean.toLowerCase())) {
      return false;
    }
    _lists[clean] = {};
    await _save();
    return true;
  }

  Future<void> deleteList(String name) async {
    _lists.remove(name);
    await _save();
  }

  Future<void> setMembership(String name, String id, bool included) async {
    final ids = _lists[name];
    if (ids == null) return;
    included ? ids.add(id) : ids.remove(id);
    await _save();
  }

  Future<void> toggleVisited(String id) async {
    _visited.contains(id) ? _visited.remove(id) : _visited.add(id);
    await _save();
  }

  Future<void> setReminder(String id, DateTime? time) async {
    if (time == null) {
      _reminders.remove(id);
    } else {
      _reminders[id] = time;
    }
    await _save();
  }

  /// Collect reminders when the app opens or resumes. Each fires only once.
  void collectDue([DateTime? clock]) {
    final now = clock ?? DateTime.now();
    final due = _reminders.entries.where((e) => !e.value.isAfter(now)).toList();
    if (due.isEmpty) return;
    for (final entry in due) {
      _inbox.insert(0, (spotId: entry.key, time: entry.value));
      _reminders.remove(entry.key);
    }
    if (_inbox.length > 100) _inbox.removeRange(100, _inbox.length);
    _save();
  }

  Future<void> clearInbox() async {
    _inbox.clear();
    await _save();
  }

  Map<String, dynamic> export() => {
    'lists': {for (final e in _lists.entries) e.key: e.value.toList()},
    'visited': _visited.toList(),
    'reminders': {
      for (final e in _reminders.entries) e.key: e.value.toIso8601String(),
    },
    'inbox': [
      for (final e in _inbox)
        {'spotId': e.spotId, 'time': e.time.toIso8601String()},
    ],
  };

  Future<void> clear() async {
    _lists.clear();
    _visited.clear();
    _reminders.clear();
    _inbox.clear();
    await _save();
  }
}
