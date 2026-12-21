import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/spot.dart';
import '../services/light_reminder.dart';
import '../state/app_state.dart';
import '../state/spot_library.dart';
import '../theme/app_animations.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/ui_kit.dart';
import 'spot_detail_screen.dart';
import 'spot_list_screen.dart';

Future<void> _createList(BuildContext context, SpotLibrary library) async {
  var name = '';
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Create a list'),
      content: TextField(
        autofocus: true,
        maxLength: 40,
        decoration: const InputDecoration(labelText: 'List name'),
        onChanged: (value) => name = value,
        onSubmitted: (_) => Navigator.of(context).pop(true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Create'),
        ),
      ],
    ),
  );
  if (accepted != true) return;
  final created = await library.createList(name);
  if (!created && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Enter a unique list name.')));
  }
}

void showSpotPlanningSheet(BuildContext context, Spot spot) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => Consumer<AppState>(
      builder: (context, state, _) {
        final library = state.library;
        final reminder = library.reminder(spot.id);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Plan this spot',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Visited'),
                  subtitle: const Text('Add a stamp to your personal library.'),
                  value: library.visited(spot.id),
                  onChanged: (_) => library.toggleVisited(spot.id),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_outlined),
                  title: Text(
                    reminder == null
                        ? 'Remind me of golden hour'
                        : 'Remove light reminder',
                  ),
                  subtitle: Text(
                    reminder == null
                        ? 'Notify me for the next available light window.'
                        : 'Scheduled for ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(reminder))} on ${MaterialLocalizations.of(context).formatMediumDate(reminder)}',
                  ),
                  onTap: () async {
                    if (reminder != null) {
                      await LightReminderService.cancel(spot.id);
                      await library.setReminder(spot.id, null);
                      return;
                    }
                    final time = nextGoldenHour(spot, DateTime.now());
                    final ok =
                        time != null &&
                        await LightReminderService.schedule(spot, time);
                    if (ok) await library.setReminder(spot.id, time);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Light reminder scheduled.'
                              : time == null
                              ? 'No nearby golden hour was found.'
                              : 'Allow notifications in device settings to schedule a reminder.',
                        ),
                      ),
                    );
                  },
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your lists',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _createList(context, library),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('New list'),
                    ),
                  ],
                ),
                for (final name in library.listNames)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(name),
                    value: library.idsIn(name).contains(spot.id),
                    onChanged: (value) =>
                        library.setMembership(name, spot.id, value ?? false),
                  ),
                if (library.listNames.isEmpty)
                  Text(
                    'Create a list to group spots for a trip.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key, this.inbox = false});
  final bool inbox;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final library = state.library;
    void openList(String title, Iterable<String> ids) {
      Navigator.of(context).push(
        AppMotion.slideUp(
          SpotListScreen(
            title: title,
            subtitle: 'Your personal spots.',
            spotIds: ids.toList(),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ScreenTitle(
                title: inbox ? 'Notifications' : 'Your library',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(height: 20),
              if (inbox) ...[
                if (library.inbox.isEmpty)
                  const Text(
                    'Your light reminders will appear here when they are due.',
                  ),
                for (final item in library.inbox)
                  ListTile(
                    leading: const Icon(Icons.wb_sunny_outlined),
                    title: Text(
                      state.spotById(item.spotId)?.title ?? 'Light reminder',
                    ),
                    subtitle: Text(
                      MaterialLocalizations.of(context)
                          .formatMediumDate(item.time),
                    ),
                    onTap: state.spotById(item.spotId) == null
                        ? null
                        : () => Navigator.of(context).push(
                            AppMotion.slideUp(
                              SpotDetailScreen(spotId: item.spotId),
                            ),
                          ),
                  ),
                if (library.inbox.isNotEmpty)
                  TextButton(
                    onPressed: library.clearInbox,
                    child: const Text('Clear history'),
                  ),
              ] else ...[
                Text(
                  'Lists and stamps are stored on this device.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                ListTile(
                  leading: const Icon(Icons.check_circle_outline_rounded),
                  title: const Text('Visited spots'),
                  subtitle: Text('${library.visitedCount} stamps'),
                  onTap: () => openList(
                    'Visited spots',
                    state.spots
                        .where((s) => library.visited(s.id))
                        .map((s) => s.id),
                  ),
                ),
                for (final name in library.listNames)
                  ListTile(
                    leading: const Icon(Icons.collections_bookmark_outlined),
                    title: Text(name),
                    subtitle: Text('${library.idsIn(name).length} spots'),
                    onTap: () => openList(name, library.idsIn(name)),
                    trailing: IconButton(
                      tooltip: 'Delete $name',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text('Delete $name?'),
                            content: const Text(
                              'The spots themselves will remain saved.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) await library.deleteList(name);
                      },
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => _createList(context, library),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create a list'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
