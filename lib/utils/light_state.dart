import 'dart:math' as math;

import 'solar.dart';

/// The part of the day a photographer is actually in.
enum LightPhase { night, blueHour, goldenHour, daylight }

/// What the light is doing right now, and what happens next.
class LightNow {
  LightNow({
    required this.phase,
    required this.nextChange,
    required this.nextLabel,
    DateTime? at,
    this.isPolarDay = false,
    this.isPolarNight = false,
  }) : at = at ?? DateTime.now();

  /// The moment this status was computed for. All countdowns measure from it,
  /// so a card built for a chosen hour does not compare against wall time.
  final DateTime at;

  final LightPhase phase;

  /// When the phase changes next, or null when the sun never sets/rises.
  final DateTime? nextChange;

  /// What that change is, e.g. `Golden hour starts`.
  final String nextLabel;

  final bool isPolarDay;
  final bool isPolarNight;

  /// Short name of the current light.
  String get phaseLabel => switch (phase) {
    LightPhase.night => 'Night',
    LightPhase.blueHour => 'Blue hour',
    LightPhase.goldenHour => 'Golden hour',
    LightPhase.daylight => 'Daylight',
  };

  /// One sentence a photographer can act on.
  String get advice => switch (phase) {
    LightPhase.night => 'Tripod weather. Blue hour comes back before sunrise.',
    LightPhase.blueHour => 'Cool even light. Long exposures work well now.',
    LightPhase.goldenHour => 'Warm, low sun. Shoot now — this is the window.',
    LightPhase.daylight => 'Hard, high sun. Look for shade and reflections.',
  };

  /// Time left in the current phase, or null at the poles.
  Duration? get untilNext {
    final next = nextChange;
    if (next == null) return null;
    final left = next.difference(at);
    return left.isNegative ? Duration.zero : left;
  }

  /// `42 min`, `2 h 10 min`, or `—`.
  String get untilLabel {
    final left = untilNext;
    if (left == null) return '—';
    if (left.inMinutes < 1) return 'now';
    if (left.inHours < 1) return '${left.inMinutes} min';
    final hours = left.inHours;
    final minutes = left.inMinutes % 60;
    return minutes == 0 ? '$hours h' : '$hours h $minutes min';
  }
}

/// Pure, offline light engine: a spot's name for its light, the phase it is in
/// right now, and how long is left.
class LightEngine {
  LightEngine._();

  static LightNow now({
    required double latitude,
    required double longitude,
    DateTime? at,
  }) {
    final moment = at ?? DateTime.now();
    final times = SolarCalculator.forLocation(
      latitude: latitude,
      longitude: longitude,
      date: moment,
    );

    if (times.isPolarDay) {
      return LightNow(
        phase: LightPhase.daylight,
        nextChange: null,
        nextLabel: 'Sun does not set today',
        at: moment,
        isPolarDay: true,
      );
    }
    if (times.isPolarNight) {
      return LightNow(
        phase: LightPhase.night,
        nextChange: null,
        nextLabel: 'Sun does not rise today',
        at: moment,
        isPolarNight: true,
      );
    }

    final sunrise = times.sunrise;
    final sunset = times.sunset;
    if (sunrise == null || sunset == null) {
      return LightNow(
        phase: LightPhase.daylight,
        nextChange: null,
        nextLabel: 'No sunrise or sunset today',
        at: moment,
      );
    }

    final blueStart = sunrise.subtract(const Duration(minutes: 30));
    final goldenMorningEnd = times.morningGoldenEnd ?? sunrise;
    final goldenEveningStart = times.eveningGoldenStart ?? sunset;
    final blueEnd = times.eveningBlueEnd ?? sunset;

    final events = <({DateTime at, String label, LightPhase phase})>[
      (at: blueStart, label: 'Blue hour starts', phase: LightPhase.blueHour),
      (at: sunrise, label: 'Sunrise', phase: LightPhase.goldenHour),
      (
        at: goldenMorningEnd,
        label: 'Golden hour ends',
        phase: LightPhase.daylight,
      ),
      (
        at: goldenEveningStart,
        label: 'Golden hour starts',
        phase: LightPhase.goldenHour,
      ),
      (at: sunset, label: 'Sunset', phase: LightPhase.blueHour),
      (at: blueEnd, label: 'Blue hour ends', phase: LightPhase.night),
    ];

    var phase = LightPhase.night;
    for (final event in events) {
      if (moment.isBefore(event.at)) break;
      phase = event.phase;
    }

    final next = events.where((event) => event.at.isAfter(moment)).firstOrNull;
    return LightNow(
      phase: phase,
      nextChange: next?.at,
      nextLabel: next?.label ?? 'Sunrise tomorrow',
      at: moment,
    );
  }

  /// The compass bearing of the sun, in degrees from true north, clockwise.
  static double sunAzimuth({
    required double latitude,
    required double longitude,
    required DateTime at,
  }) {
    final position = _sunPosition(latitude, longitude, at);
    return position.azimuth;
  }

  /// The sun's height above the horizon, in degrees. Negative at night.
  static double sunElevation({
    required double latitude,
    required double longitude,
    required DateTime at,
  }) {
    final position = _sunPosition(latitude, longitude, at);
    return position.elevation;
  }

  /// NOAA's approximate solar position, good to about a quarter of a degree —
  /// far more than a framing dial needs.
  static ({double azimuth, double elevation}) _sunPosition(
    double latitude,
    double longitude,
    DateTime at,
  ) {
    final utc = at.toUtc();
    final dayOfYear =
        utc.difference(DateTime.utc(utc.year, 1, 1)).inDays + 1;
    final minutes = utc.hour * 60 + utc.minute + utc.second / 60;

    final gamma = 2 * math.pi / 365 * (dayOfYear - 1);
    final eqTime = 229.18 *
        (0.000075 +
            0.001868 * math.cos(gamma) -
            0.032077 * math.sin(gamma) -
            0.014615 * math.cos(2 * gamma) -
            0.040849 * math.sin(2 * gamma));
    final decl = 0.006918 -
        0.399912 * math.cos(gamma) +
        0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) +
        0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) +
        0.00148 * math.sin(3 * gamma);

    final trueSolarMinutes = minutes + eqTime + 4 * longitude;
    final hourAngleDeg = trueSolarMinutes / 4 - 180;
    final hourAngle = hourAngleDeg * math.pi / 180;
    final latRad = latitude * math.pi / 180;

    final cosZenith = math.sin(latRad) * math.sin(decl) +
        math.cos(latRad) * math.cos(decl) * math.cos(hourAngle);
    final zenith = math.acos(cosZenith.clamp(-1.0, 1.0));
    final elevation = 90 - zenith * 180 / math.pi;

    final sinZenith = math.sin(zenith);
    double azimuth;
    if (sinZenith.abs() < 1e-6) {
      azimuth = 180;
    } else {
      final cosAzimuth =
          (math.sin(latRad) * cosZenith - math.sin(decl)) /
              (math.cos(latRad) * sinZenith);
      final base = math.acos(cosAzimuth.clamp(-1.0, 1.0)) * 180 / math.pi;
      azimuth = hourAngleDeg > 0 ? 360 - base : base;
    }
    return (azimuth: azimuth, elevation: elevation);
  }
}
