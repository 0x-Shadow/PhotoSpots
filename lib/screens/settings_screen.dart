import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../map/tile_sources.dart';
import '../state/auth_state.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/settings_tiles.dart';
import 'settings_pages.dart';

/// Settings is a hub, not a dump: a short list of pages, each with one job.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final settings = context.watch<SettingsState>();
    final basemap = TileSources.byId(
      settings.mapStyle,
      cartoApiKey: settings.cartoApiKey,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              _AccountCard(
                signedIn: auth.isSignedIn,
                name: auth.isSignedIn ? auth.displayName : 'Browsing as guest',
                subtitle: auth.isSignedIn
                    ? auth.email
                    : 'Sign in to publish and sync your saves',
              ),
              const SizedBox(height: 22),
              SettingsSection(
                title: 'You',
                children: [
                  SettingsRow(
                    icon: Icons.person_outline_rounded,
                    label: 'Account',
                    subtitle: auth.isSignedIn
                        ? 'Profile, password, deletion'
                        : 'Sign in or create an account',
                    onTap: () => _open(context, const AccountSettingsPage()),
                  ),
                  SettingsRow(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Feed',
                    subtitle: settings.personalizeFeed
                        ? 'Personalized · sorted by light and saves'
                        : 'Chronological community picks',
                    onTap: () => _open(context, const FeedSettingsPage()),
                  ),
                ],
              ),
              SettingsSection(
                title: 'App',
                children: [
                  SettingsRow(
                    icon: Icons.map_outlined,
                    label: 'Map & display',
                    subtitle: '${basemap.label} · '
                        '${settings.metricUnits ? 'kilometres' : 'miles'}',
                    onTap: () => _open(context, const MapSettingsPage()),
                  ),
                  SettingsRow(
                    icon: Icons.sd_storage_outlined,
                    label: 'Data & storage',
                    subtitle: 'Permissions, cache, export',
                    onTap: () => _open(context, const DataSettingsPage()),
                  ),
                  SettingsRow(
                    icon: Icons.info_outline_rounded,
                    label: 'About, updates & legal',
                    trailingText: 'v${AppInfo.version}',
                    onTap: () => _open(context, const AboutSettingsPage()),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Center(
                child: Text(
                  'PhotoSpot · Lisbon field guide',
                  style: TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(AppMotion.slideUp(page));
  }
}

/// Two letters at most, from the display name.
String _initials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return '·';
  final first = words.first;
  if (words.length == 1) {
    return first.substring(0, first.length >= 2 ? 2 : 1).toUpperCase();
  }
  final last = words.last;
  return '${first.substring(0, 1)}${last.substring(0, 1)}'.toUpperCase();
}

/// The top card: who you are, and the door to the account page.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.signedIn,
    required this.name,
    required this.subtitle,
  });

  final bool signedIn;
  final String name;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return PressButton(
      onTap: () => Navigator.of(context).push(
        AppMotion.slideUp(const AccountSettingsPage()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.hairline),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: signedIn
                      ? const [Color(0xFFEAD9C3), Color(0xFFD8C3A5)]
                      : const [Color(0xFFE8E4DC), Color(0xFFDAD4C9)],
                ),
              ),
              child: Text(
_initials(name),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textFaint,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
