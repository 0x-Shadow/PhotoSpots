import 'dart:convert';

import 'package:http/http.dart' as http;

/// A short weather summary for a spot: what decides whether tonight's light is
/// worth a trip.
class SpotWeather {
  const SpotWeather({
    required this.cloudCover,
    required this.temperatureC,
    required this.precipitationMm,
    required this.fetchedAt,
  });

  /// Percent of the sky covered by cloud, 0–100.
  final int cloudCover;
  final double temperatureC;
  final double precipitationMm;
  final DateTime fetchedAt;

  /// Plain-language sky, for the card.
  String get skyLabel {
    if (cloudCover <= 15) return 'Clear sky';
    if (cloudCover <= 40) return 'Mostly clear';
    if (cloudCover <= 70) return 'Broken cloud';
    return 'Overcast';
  }

  /// Whether the light window is likely to show. Not a promise.
  String get lightHint {
    if (precipitationMm >= 0.5) return 'Rain may hide the light.';
    if (cloudCover <= 15) return 'Best chance of clean light.';
    if (cloudCover <= 40) return 'Good light, some texture in the sky.';
    if (cloudCover <= 70) return 'Dramatic sky. Light may be patchy.';
    return 'Soft, flat light. Good for mood, not for sunsets.';
  }
}

/// Open-Meteo: keyless, no account, current conditions only.
class WeatherService {
  const WeatherService({this.client});

  final http.Client? client;

  static final Map<String, SpotWeather> _cache = {};

  /// Cached for 15 minutes and keyed on a ~1 km cell, so scrolling the home
  /// screen never hammers the API.
  static const _ttl = Duration(minutes: 15);

  Future<SpotWeather?> current({
    required double latitude,
    required double longitude,
  }) async {
    final key =
        '${latitude.toStringAsFixed(2)},${longitude.toStringAsFixed(2)}';
    final cached = _cache[key];
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt) < _ttl) {
      return cached;
    }

    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(3),
      'longitude': longitude.toStringAsFixed(3),
      'current': 'temperature_2m,cloud_cover,precipitation',
      'timezone': 'auto',
    });

    final owned = client ?? http.Client();
    try {
      final response = await owned
          .get(uri, headers: const {'User-Agent': 'com.photospot.app'})
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      final current = body is Map<String, dynamic>
          ? body['current'] as Map<String, dynamic>?
          : null;
      if (current == null) return null;
      final weather = SpotWeather(
        cloudCover: (current['cloud_cover'] as num?)?.round().clamp(0, 100) ??
            0,
        temperatureC: (current['temperature_2m'] as num?)?.toDouble() ?? 0,
        precipitationMm:
            (current['precipitation'] as num?)?.toDouble() ?? 0,
        fetchedAt: DateTime.now(),
      );
      _cache[key] = weather;
      return weather;
    } catch (_) {
      // Weather is a bonus, never a blocker: a failed call shows nothing.
      return null;
    } finally {
      if (client == null) owned.close();
    }
  }

  /// Drops the cache. Used by tests and by "clear cached data" in settings.
  static void clearCache() => _cache.clear();
}
