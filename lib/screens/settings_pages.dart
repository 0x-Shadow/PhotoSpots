import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../map/tile_sources.dart';
import '../services/crash_log.dart';
import '../services/update_service.dart';
import '../state/app_state.dart';
import '../state/auth_state.dart';
import '../state/location_outcome.dart';
import '../state/settings_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/location_prompt.dart';
import '../widgets/settings_tiles.dart';
import '../widgets/update_sheet.dart';
import 'auth_screen.dart';
import 'legal_screen.dart';

/// Shared link/copy helpers for the settings pages.
Future<void> openExternal(BuildContext context, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      messenger.showSnackBar(SnackBar(content: SelectableText(uri.toString())));
    }
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: SelectableText(uri.toString())));
  }
}

// ---------------------------------------------------------------------------
// Account
// ---------------------------------------------------------------------------

class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final app = context.watch<AppState>();

    return SettingsPage(
      title: 'Account',
      children: [
        if (!auth.isSignedIn) ...[
          SettingsSection(
            title: 'Status',
            children: [
              const SettingsInfoRow(label: 'You are', value: 'Guest'),
              if (AuthState.supportsAccounts)
                SettingsRow(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Sign in or create account',
                  subtitle: 'Publish spots, comment and sync your saves',
                  onTap: () =>
                      Navigator.of(context)
                          .push(AppMotion.slideUp(const AuthScreen())),
                ),
            ],
          ),
        ] else ...[
          SettingsSection(
            title: 'Profile',
            children: [
              SettingsRow(
                icon: Icons.edit_outlined,
                label: 'Edit profile',
                subtitle: '${auth.displayName} · ${auth.email}',
                onTap: () => showEditProfileSheet(context),
              ),
              if (auth.city.isNotEmpty)
                SettingsInfoRow(label: 'Home city', value: auth.city),
              SettingsInfoRow(label: 'Account', value: auth.statusLabel),
            ],
          ),
          SettingsSection(
            title: 'Security',
            children: [
              SettingsRow(
                icon: Icons.lock_reset_rounded,
                label: 'Change password',
                onTap: () => _changePassword(context, auth),
              ),
              if (app.blockedUserIds.isNotEmpty)
                SettingsRow(
                  icon: Icons.block_rounded,
                  label: 'Blocked users',
                  trailingText: '${app.blockedUserIds.length}',
                  onTap: () => _manageBlockedUsers(context, app),
                ),
              SettingsRow(
                icon: Icons.logout_rounded,
                label: 'Sign out',
                onTap: () async {
                  await auth.signOut();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('Signed out.')));
                },
              ),
            ],
          ),
          SettingsSection(
            title: 'Danger zone',
            footnote:
                'Deleting removes your profile, spots, saves, likes and '
                'comments. It cannot be undone.',
            children: [
              SettingsRow(
                icon: Icons.delete_forever_outlined,
                label: 'Delete account',
                danger: true,
                onTap: () => _deleteAccount(context, auth, app),
              ),
            ],
          ),
        ],
        SettingsSection(
          title: 'Account removal without the app',
          footnote:
              'Google Play asks for a web page that works after an '
              'uninstall. This opens that page.',
          children: [
            SettingsRow(
              icon: Icons.link_rounded,
              label: 'Delete account on the web',
              onTap: () =>
                  openExternal(context, Uri.parse(AppInfo.accountDeletionUrl)),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _changePassword(BuildContext context, AuthState auth) async {
    final controller = TextEditingController();
    String? error;
    final newPass = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Change password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password',
                  hintText: '8+ characters, letters and numbers',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final err = Validators.password(controller.text);
                if (err != null) {
                  setDialogState(() => error = err);
                  return;
                }
                Navigator.of(dialogContext).pop(controller.text);
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (newPass == null || !context.mounted) return;
    final res = await auth.updatePassword(newPass);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(res.message ?? 'Done.')));
  }

  Future<void> _manageBlockedUsers(BuildContext context, AppState app) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final blocked = app.blockedUserIds.toList();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Blocked users',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (blocked.isEmpty)
                    Text(
                      'No blocked users.',
                      style: TextStyle(color: AppColors.textSecondary),
                    )
                  else
                    for (final id in blocked)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'User ${id.length > 8 ? id.substring(0, 8) : id}',
                          style: TextStyle(color: AppColors.textPrimary),
                        ),
                        trailing: TextButton(
                          onPressed: () async {
                            await app.unblockUser(id);
                            setSheetState(() {});
                          },
                          child: const Text('Unblock'),
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _deleteAccount(
    BuildContext context,
    AuthState auth,
    AppState app,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your account, profile, saved list, likes, '
          'and comments. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep account'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final res = await auth.deleteAccount();
    if (!context.mounted) return;
    if (res.success) await app.clearAllLocalActivity();
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(res.message ?? 'Account deleted.')));
  }
}

// ---------------------------------------------------------------------------
// Map & display
// ---------------------------------------------------------------------------

class MapSettingsPage extends StatefulWidget {
  const MapSettingsPage({super.key});

  @override
  State<MapSettingsPage> createState() => _MapSettingsPageState();
}

class _MapSettingsPageState extends State<MapSettingsPage> {
  late final TextEditingController _cartoController;
  bool _obscureCarto = true;

  @override
  void initState() {
    super.initState();
    _cartoController = TextEditingController(
      text: context.read<SettingsState>().cartoApiKey,
    );
  }

  @override
  void dispose() {
    _cartoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsState>();

    return SettingsPage(
      title: 'Map & display',
      children: [
        SettingsSection(
          title: 'Basemap',
          footnote: settings.cartoApiKey.isEmpty
              ? 'Paste a CARTO API key to use this style.'
              : 'CARTO is served with your own key.',
          children: [
            SettingsChoiceRow(
              label: 'Match appearance',
              selected: settings.mapStyle == 'auto',
              onTap: () => settings.setMapStyle('auto'),
            ),
            for (final style in [
              TileSources.dark,
              TileSources.light,
              TileSources.street,
              TileSources.carto(settings.cartoApiKey),
            ])
              SettingsChoiceRow(
                label: style.label,
                selected: settings.mapStyle == style.id,
                onTap: () => settings.setMapStyle(style.id),
              ),
          ],
        ),
        SettingsSection(
          title: 'CARTO key',
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: TextField(
                key: const ValueKey('carto_key_field'),
                controller: _cartoController,
                obscureText: _obscureCarto,
                onChanged: settings.setCartoApiKey,
                decoration: InputDecoration(
                  hintText: 'Paste your CARTO API key',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _obscureCarto ? 'Show key' : 'Hide key',
                        onPressed: () =>
                            setState(() => _obscureCarto = !_obscureCarto),
                        icon: Icon(
                          _obscureCarto
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          size: 18,
                        ),
                      ),
                      if (settings.cartoApiKey.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear key',
                          onPressed: () {
                            _cartoController.clear();
                            settings.setCartoApiKey('');
                            if (settings.mapStyle == 'carto') {
                              settings.setMapStyle('dark');
                            }
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        SettingsSection(
          title: 'Pins & units',
          children: [
            SettingsSwitchRow(
              title: 'Photo map pins',
              subtitle: 'Show spot photos inside map pins',
              value: settings.mapPhotoPins,
              onChanged: settings.setMapPhotoPins,
            ),
            SettingsSwitchRow(
              title: 'Cluster nearby pins',
              subtitle: 'Group pins when zoomed out',
              value: settings.clusterMapPins,
              onChanged: settings.setClusterMapPins,
            ),
            SettingsSwitchRow(
              title: 'Metric distances',
              subtitle: 'Kilometres instead of miles',
              value: settings.metricUnits,
              onChanged: settings.setMetricUnits,
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Feed
// ---------------------------------------------------------------------------

class FeedSettingsPage extends StatelessWidget {
  const FeedSettingsPage({super.key});

  static const _sorts = [
    ('recommended', 'Recommended for you'),
    ('nearest', 'Nearest'),
    ('top_rated', 'Top rated'),
    ('saved', 'Most saved'),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsState>();
    final app = context.watch<AppState>();
    final sortLabel = _sorts
        .firstWhere(
          (option) => option.$1 == settings.defaultMapSort,
          orElse: () => _sorts.first,
        )
        .$2;

    return SettingsPage(
      title: 'Feed',
      children: [
        SettingsSection(
          title: 'Recommendations',
          children: [
            SettingsSwitchRow(
              title: 'Personalized recommendations',
              subtitle: 'Blend your saves, likes and shooting light',
              value: settings.personalizeFeed,
              onChanged: settings.setPersonalizeFeed,
            ),
            SettingsRow(
              icon: Icons.sort_rounded,
              label: 'Default map sort',
              trailingText: sortLabel,
              onTap: () => _chooseSort(context, settings),
            ),
          ],
        ),
        SettingsSection(
          title: 'What the app learned',
          children: [
            SettingsInfoRow(
              label: 'From',
              value:
                  '${app.savedIds.length} saves · '
                  '${app.likedCount} likes · ${app.viewedCount} views',
            ),
            SettingsInfoRow(
              label: 'Top interest',
              value: app.topInterests.isEmpty
                  ? 'Not enough activity yet'
                  : app.topInterests.first,
            ),
            SettingsRow(
              icon: Icons.restart_alt_rounded,
              label: 'Clear view history',
              onTap: () async {
                await app.clearViewHistory();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('View history cleared.')),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _chooseSort(BuildContext context, SettingsState settings) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Default map sort',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            for (final option in _sorts)
              ListTile(
                onTap: () => Navigator.of(sheetContext).pop(option.$1),
                title: Text(
                  option.$2,
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                trailing: settings.defaultMapSort == option.$1
                    ? Icon(Icons.check_rounded, color: AppColors.accent)
                    : null,
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (picked != null) await settings.setDefaultMapSort(picked);
  }
}

// ---------------------------------------------------------------------------
// Data & storage
// ---------------------------------------------------------------------------

class DataSettingsPage extends StatelessWidget {
  const DataSettingsPage({super.key});

  static String _locationStatus(LocationOutcome? outcome) => switch (outcome) {
    LocationOutcome.granted => 'Ready',
    null => 'Not requested yet',
    LocationOutcome.servicesOff => 'Location services off',
    LocationOutcome.blocked => 'Blocked in system settings',
    LocationOutcome.denied => 'Not granted',
    LocationOutcome.failed => 'Unavailable',
  };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final auth = context.watch<AuthState>();

    return SettingsPage(
      title: 'Data & storage',
      children: [
        SettingsSection(
          title: 'Permissions',
          children: [
            SettingsInfoRow(
              label: 'Location',
              value: _locationStatus(app.lastLocationOutcome),
            ),
            SettingsRow(
              icon: Icons.location_on_outlined,
              label: 'Manage location',
              onTap: () =>
                  runLocationFlow(context, explain: false, appState: app),
            ),
            SettingsRow(
              icon: Icons.phonelink_setup_rounded,
              label: 'System permissions',
              subtitle: 'Camera, photos and location in OS settings',
              onTap: Geolocator.openAppSettings,
            ),
          ],
        ),
        SettingsSection(
          title: 'Storage',
          children: [
            SettingsRow(
              icon: Icons.bug_report_outlined,
              label: 'Copy error log',
              subtitle: CrashLog.isEmpty
                  ? 'No errors recorded'
                  : '${CrashLog.count} recent errors, local only',
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(
                    text: CrashLog.report(version: AppInfo.version),
                  ),
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Error log copied.')),
                );
              },
            ),
            SettingsRow(
              icon: Icons.cleaning_services_outlined,
              label: 'Clear cached images',
              onTap: () {
                PaintingBinding.instance.imageCache.clear();
                PaintingBinding.instance.imageCache.clearLiveImages();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Image cache cleared.')),
                );
              },
            ),
          ],
        ),
        SettingsSection(
          title: 'Your data',
          footnote: 'This copies a JSON summary. Nothing is sent anywhere.',
          children: [
            SettingsRow(
              icon: Icons.download_outlined,
              label: 'Export my data',
              onTap: () async {
                final json = app.exportDataSummaryJson(
                  displayName: auth.displayName,
                  email: auth.email,
                  bio: auth.bio,
                  city: auth.city,
                );
                await Clipboard.setData(ClipboardData(text: json));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Your data summary was copied.'),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// About, updates & legal
// ---------------------------------------------------------------------------

class AboutSettingsPage extends StatelessWidget {
  const AboutSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsState>();

    return SettingsPage(
      title: 'About',
      children: [
        SettingsSection(
          title: 'Version',
          children: [
            const SettingsInfoRow(label: 'PhotoSpot', value: AppInfo.version),
            if (AppInfo.updateCheckEnabled) ...[
              SettingsSwitchRow(
                title: 'Check for updates on launch',
                subtitle: 'Show a prompt when a newer release exists',
                value: settings.checkUpdates,
                onChanged: settings.setCheckUpdates,
              ),
              SettingsRow(
                icon: Icons.system_update_rounded,
                label: 'Check now',
                onTap: () => _checkNow(context),
              ),
            ],
          ],
        ),
        SettingsSection(
          title: 'Support',
          children: [
            SettingsRow(
              icon: Icons.mail_outline_rounded,
              label: 'Contact support',
              subtitle: AppInfo.supportEmail,
              onTap: () => _support(context),
            ),
            SettingsRow(
              icon: Icons.language_rounded,
              label: 'Website',
              subtitle: 'Lisbon photo spots · field guide',
              onTap: () => openExternal(context, AppInfo.sitePage),
            ),
            SettingsRow(
              icon: Icons.code_rounded,
              label: 'Source code',
              subtitle: 'Releases and the issue tracker',
              onTap: () => openExternal(context, AppInfo.releasesPage),
            ),
          ],
        ),
        SettingsSection(
          title: 'Legal',
          children: [
            SettingsRow(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy Policy',
              onTap: () => Navigator.of(context).push(
                AppMotion.slideUp(const LegalScreen(doc: LegalDoc.privacy)),
              ),
            ),
            SettingsRow(
              icon: Icons.gavel_rounded,
              label: 'Terms of Service',
              onTap: () => Navigator.of(
                context,
              ).push(AppMotion.slideUp(const LegalScreen(doc: LegalDoc.terms))),
            ),
            SettingsRow(
              icon: Icons.shield_outlined,
              label: 'Community Guidelines',
              onTap: () => Navigator.of(context).push(
                AppMotion.slideUp(const LegalScreen(doc: LegalDoc.guidelines)),
              ),
            ),
            SettingsRow(
              icon: Icons.description_outlined,
              label: 'Open-source licenses',
              onTap: () => showLicensePage(
                context: context,
                applicationName: AppInfo.name,
                applicationVersion: AppInfo.version,
              ),
            ),
          ],
        ),
        SettingsSection(
          title: 'App data',
          children: [
            SettingsInfoRow(
              label: 'Data source',
              value: AppInfo.backendConfigured ? 'Supabase' : 'Demo',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Made for people who go out for the light.',
            style: TextStyle(color: AppColors.textFaint, fontSize: 12.5),
          ),
        ),
      ],
    );
  }

  Future<void> _checkNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final release = await UpdateService.check();
    if (!context.mounted) return;
    if (release == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('You are on the latest version.')),
      );
      return;
    }
    final action = await showUpdateSheet(context, release);
    if (!context.mounted) return;
    await handleUpdateAction(context, release, action);
  }

  Future<void> _support(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: AppInfo.supportEmail,
      queryParameters: {
        'subject': '${AppInfo.name} v${AppInfo.version} support',
      },
    );
    try {
      final opened = await launchUrl(uri);
      if (opened || !context.mounted) return;
    } catch (_) {}
    if (!context.mounted) return;
    await Clipboard.setData(const ClipboardData(text: AppInfo.supportEmail));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Support email copied: ${AppInfo.supportEmail}'),
      ),
    );
  }
}
