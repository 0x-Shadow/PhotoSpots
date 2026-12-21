import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/app_state.dart';
import '../utils/solar.dart';

/// Publishes a small snapshot to the platform home-screen widget.
class LightWidgetSync extends StatefulWidget {
  const LightWidgetSync({super.key, required this.state, required this.child});

  final AppState state;
  final Widget child;

  @override
  State<LightWidgetSync> createState() => _LightWidgetSyncState();
}

class _LightWidgetSyncState extends State<LightWidgetSync>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('photospot/light_widget');
  Timer? _timer;
  String? _lastSnapshot;

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_schedule);
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void didUpdateWidget(covariant LightWidgetSync oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_schedule);
      widget.state.addListener(_schedule);
      _schedule();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), _publish);
  }

  Future<void> _publish() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    final spots = widget.state.savedSpots;
    final candidates = spots.isNotEmpty ? spots : widget.state.recommendedSpots;
    final spot = candidates.isEmpty ? null : candidates.first;
    final now = DateTime.now();
    final windows = <Map<String, int>>[];
    for (var day = 0; spot != null && day < 3; day++) {
      final date = DateTime(now.year, now.month, now.day + day, 12);
      final times = SolarCalculator.forLocation(
        latitude: spot.location.latitude,
        longitude: spot.location.longitude,
        date: date,
      );
      for (final (start, end) in [
        (times.sunrise, times.morningGoldenEnd),
        (times.eveningGoldenStart, times.sunset),
      ]) {
        if (start != null && end != null && end.isAfter(now)) {
          windows.add({
            'start': start.millisecondsSinceEpoch,
            'end': end.millisecondsSinceEpoch,
          });
        }
      }
    }
    final snapshot = jsonEncode({
      'title': spot?.title ?? 'PhotoSpot',
      'windows': windows,
    });
    if (snapshot == _lastSnapshot) return;
    try {
      await _channel.invokeMethod<void>('update', snapshot);
      _lastSnapshot = snapshot;
    } on MissingPluginException {
      // Widget integration is unavailable in tests and other platforms.
    } on PlatformException {
      // The app remains usable if the widget cannot be refreshed.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.state.removeListener(_schedule);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
