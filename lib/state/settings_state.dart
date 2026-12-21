import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../map/tile_sources.dart';

/// User preferences persisted locally. Small on purpose: every flag here is
/// consumed by at least one screen.
class SettingsState extends ChangeNotifier {
  SettingsState();

  /// Whether to check the release channel when the app opens.
  static const checkUpdatesKey = 'check_updates';
  static const metricUnitsKey = 'metric_units';
  static const mapPhotoPinsKey = 'map_photo_pins';
  static const clusterMapPinsKey = 'cluster_map_pins';
  static const personalizeFeedKey = 'personalize_feed';
  static const defaultMapSortKey = 'default_map_sort';
  static const mapStyleKey = 'map_style';
  static const cartoApiKeyKey = 'carto_api_key';
  static const acceptedGuidelinesKey = 'accepted_guidelines';
  static const themeModeKey = 'theme_mode';

  bool _checkUpdates = true;
  bool _metricUnits = true;
  bool _mapPhotoPins = false;
  bool _clusterMapPins = true;
  bool _personalizeFeed = true;
  String _defaultMapSort = 'recommended';
  String _mapStyle = 'auto';
  String _cartoApiKey = '';
  bool _acceptedGuidelines = false;

  /// 'dark' or 'light'. Dark ships first because it is the reference design;
  /// the light mode is one switch away under Settings > Appearance.
  String _themeMode = 'dark';
  bool _loaded = false;

  bool get checkUpdates => _checkUpdates;
  bool get metricUnits => _metricUnits;
  bool get mapPhotoPins => _mapPhotoPins;
  bool get clusterMapPins => _clusterMapPins;
  bool get personalizeFeed => _personalizeFeed;
  String get defaultMapSort => _defaultMapSort;
  String get mapStyle => _mapStyle;
  String get cartoApiKey => _cartoApiKey;
  bool get acceptedGuidelines => _acceptedGuidelines;
  bool get loaded => _loaded;

  String get themeMode => _themeMode;
  bool get isDarkMode => _themeMode != 'light';

  /// The basemap the map screens should render right now.
  MapStyle get activeMapStyle => _mapStyle == 'auto'
      ? (isDarkMode ? TileSources.dark : TileSources.street)
      : TileSources.byId(_mapStyle, cartoApiKey: _cartoApiKey);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _checkUpdates = prefs.getBool(checkUpdatesKey) ?? true;
      _metricUnits = prefs.getBool(metricUnitsKey) ?? true;
      _mapPhotoPins = prefs.getBool(mapPhotoPinsKey) ?? false;
      _clusterMapPins = prefs.getBool(clusterMapPinsKey) ?? true;
      _personalizeFeed = prefs.getBool(personalizeFeedKey) ?? true;
      _defaultMapSort = prefs.getString(defaultMapSortKey) ?? 'recommended';
      _mapStyle = prefs.getString(mapStyleKey) ?? 'auto';
      _cartoApiKey = prefs.getString(cartoApiKeyKey) ?? '';
      _acceptedGuidelines = prefs.getBool(acceptedGuidelinesKey) ?? false;
      _themeMode = prefs.getString(themeModeKey) ?? 'dark';
    } catch (_) {
      // Keep defaults when storage is unavailable.
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setCheckUpdates(bool value) async {
    _checkUpdates = value;
    notifyListeners();
    await _write(checkUpdatesKey, value);
  }

  Future<void> setMetricUnits(bool value) async {
    _metricUnits = value;
    notifyListeners();
    await _write(metricUnitsKey, value);
  }

  Future<void> setMapPhotoPins(bool value) async {
    _mapPhotoPins = value;
    notifyListeners();
    await _write(mapPhotoPinsKey, value);
  }

  Future<void> setClusterMapPins(bool value) async {
    _clusterMapPins = value;
    notifyListeners();
    await _write(clusterMapPinsKey, value);
  }

  Future<void> setPersonalizeFeed(bool value) async {
    _personalizeFeed = value;
    notifyListeners();
    await _write(personalizeFeedKey, value);
  }

  Future<void> setDefaultMapSort(String value) async {
    _defaultMapSort = value;
    notifyListeners();
    await _writeString(defaultMapSortKey, value);
  }

  Future<void> setThemeMode(String value) async {
    _themeMode = value == 'light' ? 'light' : 'dark';
    notifyListeners();
    await _writeString(themeModeKey, _themeMode);
  }

  Future<void> setDarkMode(bool value) =>
      setThemeMode(value ? 'dark' : 'light');

  Future<void> setAcceptedGuidelines(bool value) async {
    _acceptedGuidelines = value;
    notifyListeners();
    await _write(acceptedGuidelinesKey, value);
  }

  /// Switches basemap style. Refuses a key-gated style while no key is saved
  /// so the map can never be pointed at tiles that will not render.
  Future<void> setMapStyle(String value) async {
    if (value == 'carto' && _cartoApiKey.isEmpty) return;
    _mapStyle = value;
    notifyListeners();
    await _writeString(mapStyleKey, value);
  }

  Future<void> setCartoApiKey(String value) async {
    _cartoApiKey = value.trim();
    notifyListeners();
    await _writeString(cartoApiKeyKey, _cartoApiKey);
  }

  Future<void> _write(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      // Preferences are non-critical; the in-memory value still applies.
    }
  }

  Future<void> _writeString(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {
      // Preferences are non-critical; the in-memory value still applies.
    }
  }
}
