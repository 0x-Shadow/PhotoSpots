import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../services/weather.dart';
import '../state/app_state.dart';
import '../state/settings_state.dart';
import '../theme/app_theme.dart';
import '../utils/light_state.dart';
import '../utils/solar.dart';
import 'sun_path.dart';

/// Today's light where the person is: the phase they are in, what happens
/// next, the sun's arc and the sky that decides whether it will show.
///
/// It reads from the device position when there is one, otherwise from the
/// busiest spot, so the card is never empty and never guesses a city.
class TodayLightCard extends StatefulWidget {
  const TodayLightCard({super.key, required this.fallbackSpot});

  final Spot? fallbackSpot;

  @override
  State<TodayLightCard> createState() => _TodayLightCardState();
}

class _TodayLightCardState extends State<TodayLightCard> {
  SpotWeather? _weather;
  bool _loadingWeather = true;

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  Future<void> _loadWeather() async {
    final point = _point(context);
    if (point == null) {
      setState(() => _loadingWeather = false);
      return;
    }
    final weather = await const WeatherService().current(
      latitude: point.latitude,
      longitude: point.longitude,
    );
    if (!mounted) return;
    setState(() {
      _weather = weather;
      _loadingWeather = false;
    });
  }

  /// Position of the card: the user's fix, or the fallback spot.
  ({double latitude, double longitude})? _point(BuildContext context) {
    final state = context.read<AppState>();
    if (state.hasReferenceFix) {
      return (
        latitude: state.referenceLocation.latitude,
        longitude: state.referenceLocation.longitude,
      );
    }
    final spot = widget.fallbackSpot;
    if (spot == null) return null;
    return (
      latitude: spot.location.latitude,
      longitude: spot.location.longitude,
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = _point(context);
    if (point == null) return const SizedBox.shrink();

    final metric = context.watch<SettingsState>().metricUnits;
    final now = LightEngine.now(
      latitude: point.latitude,
      longitude: point.longitude,
    );
    final times = SolarCalculator.forLocation(
      latitude: point.latitude,
      longitude: point.longitude,
      date: DateTime.now(),
    );
    final weather = _weather;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: now.phase == LightPhase.goldenHour
                      ? AppColors.star.withValues(alpha: 0.18)
                      : AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      now.phase == LightPhase.night
                          ? Icons.nightlight_round
                          : Icons.wb_sunny_rounded,
                      size: 13,
                      color: now.phase == LightPhase.goldenHour
                          ? AppColors.star
                          : AppColors.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      now.phaseLabel,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (weather != null)
                Text(
                  '${weather.skyLabel} · ${weather.temperatureC.round()}°C',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else if (_loadingWeather)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      now.nextChange == null
                          ? now.nextLabel
                          : '${now.nextLabel} in ${now.untilLabel}',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 20,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      weather?.lightHint ?? now.advice,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SunPathDial(
                latitude: point.latitude,
                longitude: point.longitude,
                size: 104,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.hairline),
          const SizedBox(height: 10),
          Row(
            children: [
              _TimeCell(
                label: 'Sunrise',
                value: SolarCalculator.formatTime(times.sunrise),
              ),
              _TimeCell(
                label: 'Golden',
                value: SolarCalculator.formatTime(times.eveningGoldenStart),
                accent: AppColors.star,
              ),
              _TimeCell(
                label: 'Sunset',
                value: SolarCalculator.formatTime(times.sunset),
              ),
              _TimeCell(
                label: 'Blue',
                value: SolarCalculator.formatTime(times.eveningBlueEnd),
                accent: AppColors.accent,
              ),
              SizedBox(
                width: 1,
                height: 26,
                child: ColoredBox(color: AppColors.hairline),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.straighten_rounded,
                size: 13,
                color: AppColors.textFaint,
              ),
              const SizedBox(width: 4),
              Text(
                metric ? 'km' : 'mi',
                style: const TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeCell extends StatelessWidget {
  const _TimeCell({required this.label, required this.value, this.accent});

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textFaint,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent ?? AppColors.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}
