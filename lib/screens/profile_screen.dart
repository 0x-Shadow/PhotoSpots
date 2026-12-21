import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../models/spot.dart';
import '../state/app_state.dart';
import '../state/auth_state.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/navigation.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/spot_image.dart';
import '../widgets/ui_kit.dart';
import 'auth_screen.dart';
import 'plan_trip_screen.dart';
import 'library_screen.dart';
import 'root_shell.dart';
import 'settings_pages.dart';
import 'settings_screen.dart';

/// Profile: who you are, the three numbers that matter, and a short menu.
/// Same layout for a guest and an account: the top block changes, never the
/// page around it.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final auth = context.watch<AuthState>();
    final saved = state.savedSpots;
    final submitted = state.submittedSpots;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.lg,
              AppSpace.xl,
              AppLayout.pageBottomPad,
            ),
            children: [
              Row(
                children: [
                  const Spacer(),
                  AppRoundButton(
                    icon: Icons.settings_rounded,
                    label: 'Settings',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const SettingsScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              if (auth.isGuest)
                const _GuestHeader()
              else
                _Identity(
                  auth: auth,
                  onEdit: () => showEditProfileSheet(context),
                ),
              const SizedBox(height: 20),
              AppCard(
                padding: EdgeInsets.zero,
                radius: AppRadius.xl,
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: StatColumn(
                            icon: Icons.photo_camera_rounded,
                            value: formatCount(submitted.length),
                            label: 'Spots',
                          ),
                        ),
                      ),
                      VerticalDivider(width: 1, color: AppColors.hairline),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: StatColumn(
                            icon: Icons.favorite_border_rounded,
                            value: formatCount(saved.length),
                            label: 'Favorites',
                          ),
                        ),
                      ),
                      VerticalDivider(width: 1, color: AppColors.hairline),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: StatColumn(
                            icon: Icons.place_outlined,
                            value: formatCount(state.viewedCount),
                            label: 'Views',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              MenuCard(
                children: [
                  MenuRow(
                    icon: Icons.collections_bookmark_outlined,
                    label: 'Your library',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const LibraryScreen())),
                  ),
                  MenuRow(
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    onTap: () => Navigator.of(
                      context,
                    ).push(AppMotion.slideUp(const LibraryScreen(inbox: true))),
                  ),
                  MenuRow(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const SettingsScreen())),
                  ),
                  MenuRow(
                    icon: Icons.info_outline_rounded,
                    label: 'About',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const AboutSettingsPage())),
                  ),
                  MenuRow(
                    icon: Icons.help_outline_rounded,
                    label: 'Help & support',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const AboutSettingsPage())),
                  ),
                  MenuRow(
                    icon: Icons.map_outlined,
                    label: 'Plan a trip',
                    onTap: () =>
                        Navigator.of(context)
                            .push(AppMotion.slideUp(const PlanTripScreen())),
                  ),
                  if (auth.isSignedIn)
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
              if (auth.isGuest && AuthState.supportsAccounts) ...[
                const SizedBox(height: 14),
                AppPill(
                  label: 'Sign in or create account',
                  expand: true,
                  tone: AppPillTone.glass,
                  onTap: () =>
                      Navigator.of(context)
                          .push(AppMotion.slideUp(const AuthScreen())),
                ),
              ],
              if (saved.isNotEmpty) ...[
                const SizedBox(height: 26),
                SectionTitle(
                  title: 'Your saves',
                  actionLabel: 'See all',
                  onAction: () => RootShell.openTab(2),
                ),
                SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: saved.length.clamp(0, 10),
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final spot = saved[i];
                      return _SaveThumb(spot: spot);
                    },
                  ),
                ),
              ],
              const SizedBox(height: 26),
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
}

class _Identity extends StatelessWidget {
  const _Identity({required this.auth, required this.onEdit});

  final AuthState auth;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Avatar(auth: auth, size: 84),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    auth.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    auth.bio.isNotEmpty
                        ? auth.bio
                        : (auth.city.isNotEmpty
                              ? 'Shooting around ${auth.city}.'
                              : 'Exploring more.'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppPill(
          label: 'Edit profile',
          icon: Icons.edit_outlined,
          tone: AppPillTone.glass,
          expand: true,
          onTap: onEdit,
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.auth, required this.size});

  final AuthState auth;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = auth.localAvatarBytes;
    final url = auth.avatarUrl;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surfaceElevated,
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: ClipOval(
        child: bytes != null
            ? Image.memory(bytes, width: size, height: size, fit: BoxFit.cover)
            : (url != null && url.isNotEmpty)
            ? Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _initials(size),
              )
            : _initials(size),
      ),
    );
  }

  Widget _initials(double size) {
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Text(
          auth.initials,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: size * 0.34,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );
  }
}

class _GuestHeader extends StatelessWidget {
  const _GuestHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceElevated,
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Icon(
                Icons.person_outline_rounded,
                color: AppColors.textSecondary,
                size: 34,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Guest',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Browse freely. Saves stay on this device.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (AuthState.supportsAccounts) ...[
          const SizedBox(height: 16),
          AppPill(
            label: 'Create account',
            tone: AppPillTone.glass,
            expand: true,
            onTap: () => Navigator.of(context)
                .push(AppMotion.slideUp(const AuthScreen(startInSignUp: true))),
          ),
        ],
      ],
    );
  }
}

class _SaveThumb extends StatelessWidget {
  const _SaveThumb({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open ${spot.title}',
      child: GestureDetector(
        onTap: () =>
            openSpot(context, spot, heroTag: 'profile-save-${spot.id}'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Hero(
            tag: 'profile-save-${spot.id}',
            child: SpotImage(photo: spot.coverPhoto, width: 84, height: 84),
          ),
        ),
      ),
    );
  }
}
