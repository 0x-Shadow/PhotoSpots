import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../state/app_state.dart';
import '../state/auth_state.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/location_prompt.dart';
import '../widgets/ui_kit.dart';
import 'settings_pages.dart';
import 'onboarding_screen.dart';

/// Settings: a hub of short rows. Appearance is the first thing on the page
/// because the mode switch is the setting people reach for most.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final settings = context.watch<SettingsState>();
    final app = context.watch<AppState>();
    final basemap = settings.activeMapStyle;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.lg,
              AppSpace.xl,
              AppLayout.pageBottomPad,
            ),
            children: [
              ScreenTitle(
                title: 'Settings',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(height: 20),
              MenuCard(
                children: [
                  MenuRow(
                    icon: settings.isDarkMode
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    label: 'Dark mode',
                    subtitle: settings.isDarkMode ? 'Ink blue' : 'Daylight',
                    showChevron: false,
                    onTap: () => settings.setDarkMode(!settings.isDarkMode),
                    trailing: Switch.adaptive(
                      value: settings.isDarkMode,
                      activeTrackColor: AppColors.accent,
                      activeThumbColor: AppColors.onAction,
                      inactiveThumbColor: AppColors.textPrimary,
                      inactiveTrackColor: AppColors.hairline,
                      onChanged: settings.setDarkMode,
                    ),
                  ),
                  MenuRow(
                    icon: Icons.my_location_rounded,
                    label: 'Allow location',
                    subtitle: app.hasUserLocation
                        ? 'On. Distances use where you are now.'
                        : 'Off. Distances use your last known place.',
                    onTap: () => runLocationFlow(context, appState: app),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              const _GroupTitle('Account'),
              MenuCard(
                children: [
                  MenuRow(
                    icon: Icons.person_outline_rounded,
                    label: auth.isSignedIn
                        ? auth.displayName
                        : 'Browsing as guest',
                    subtitle: auth.isSignedIn
                        ? auth.email
                        : 'Sign in to publish spots and sync saves',
                    onTap: () => _open(context, const AccountSettingsPage()),
                  ),
                  MenuRow(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Feed',
                    subtitle: settings.personalizeFeed
                        ? 'Personalized by taste and light'
                        : 'Chronological community picks',
                    onTap: () => _open(context, const FeedSettingsPage()),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              const _GroupTitle('App'),
              MenuCard(
                children: [
                  MenuRow(
                    icon: Icons.map_outlined,
                    label: 'Map & display',
                    subtitle:
                        '${basemap.label}, ${settings.metricUnits ? 'kilometres' : 'miles'}',
                    onTap: () => _open(context, const MapSettingsPage()),
                  ),
                  MenuRow(
                    icon: Icons.sd_storage_outlined,
                    label: 'Data & storage',
                    subtitle: 'Permissions, cache, export',
                    onTap: () => _open(context, const DataSettingsPage()),
                  ),
                  MenuRow(
                    icon: Icons.school_outlined,
                    label: 'How to use PhotoSpot',
                    subtitle: 'A quick guide to exploring and sharing',
                    onTap: () => Navigator.of(context).push(
                      AppMotion.slideUp(
                        Builder(
                          builder: (guideContext) => OnboardingScreen(
                            onDone: () => Navigator.of(guideContext).pop(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  MenuRow(
                    icon: Icons.info_outline_rounded,
                    label: 'About, updates & legal',
                    trailing: Text(
                      'v${AppInfo.version}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    onTap: () => _open(context, const AboutSettingsPage()),
                  ),
                ],
              ),
              if (auth.isSignedIn) ...[
                const SizedBox(height: 26),
                MenuCard(
                  children: [
                    MenuRow(
                      icon: Icons.logout_rounded,
                      label: 'Log out',
                      danger: true,
                      showChevron: false,
                      onTap: () async {
                        await auth.signOut();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Logged out.')),
                        );
                      },
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Center(
                child: Text(
                  '${AppInfo.name} v${AppInfo.version}',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12),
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

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
