import 'package:flutter/services.dart';

import '../models/spot.dart';
import '../utils/solar.dart';

/// The next available golden-hour start, using the device's local time zone.
DateTime? nextGoldenHour(Spot spot, DateTime now) {
  for (var day = 0; day < 3; day++) {
    final date = DateTime(now.year, now.month, now.day + day, 12);
    final solar = SolarCalculator.forLocation(
      latitude: spot.location.latitude,
      longitude: spot.location.longitude,
      date: date,
    );
    for (final time in [solar.sunrise, solar.eveningGoldenStart]) {
      if (time != null && time.isAfter(now)) return time;
    }
  }
  return null;
}

class LightReminderService {
  static const _channel = MethodChannel('photospot/light_reminders');

  static Future<bool> schedule(Spot spot, DateTime time) async {
    try {
      return await _channel.invokeMethod<bool>('schedule', {
            'id': spot.id,
            'title': 'Golden hour at ${spot.title}',
            'time': time.millisecondsSinceEpoch,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> cancel(String id) async {
    try {
      await _channel.invokeMethod<void>('cancel', id);
    } on PlatformException {
      // The local reminder can still be removed.
    } on MissingPluginException {
      // Native notifications are unavailable in widget tests.
    }
  }
}
