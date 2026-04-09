import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import '../models/calendar_model.dart';
import '../providers/events_provider.dart';
import '../services/google_calendar_service.dart';
import '../services/outlook_service.dart';
import '../theme/app_theme.dart';

// ─── Theme mode provider ─────────────────────────────────────────────────────
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final calendars = ref.watch(calendarsProvider).value ?? [];
    final syncStatus = ref.watch(syncStatusProvider);
    final google = GoogleCalendarService();
    final outlook = OutlookService();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          // ─── Appearance ─────────────────────────────────────────────────
          _SectionHeader('Appearance'),
          ListTile(
            leading: const Icon(Icons.dark_mode_rounded),
            title: const Text('Theme'),
            subtitle: Text(_themeModeLabel(themeMode)),
            onTap: () => _pickThemeMode(context, ref, themeMode),
          ),

          // ─── Calendars & Sync ────────────────────────────────────────────
          _SectionHeader('Calendars'),

          ...calendars.map((cal) => _CalendarTile(calendar: cal)),

          // ─── Connect accounts ────────────────────────────────────────────
          _SectionHeader('Connected accounts'),

          // Google
          _AccountTile(
            icon: const _GoogleIcon(),
            title: 'Google Calendar',
            subtitle: google.isSignedIn
                ? google.userEmail ?? 'Connected'
                : 'Not connected',
            isConnected: google.isSignedIn,
            onConnect: () => _connectGoogle(context, ref),
            onDisconnect: () => _disconnectGoogle(context, ref, google),
          ),

          // Outlook
          _AccountTile(
            icon: const _OutlookIcon(),
            title: 'Outlook / Microsoft',
            subtitle: outlook.isSignedIn
                ? outlook.userEmail ?? 'Connected'
                : 'Not connected',
            isConnected: outlook.isSignedIn,
            onConnect: () => _connectOutlook(context, ref),
            onDisconnect: () => _disconnectOutlook(context, ref, outlook),
          ),

          // Sync now
          if (google.isSignedIn || outlook.isSignedIn) ...[
            const Gap(8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FilledButton.tonal(
                onPressed: syncStatus == SyncStatus.syncing
                    ? null
                    : () => ref.read(syncServiceProvider).syncAll(),
                child: syncStatus == SyncStatus.syncing
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child:
                                CircularProgressIndicator(strokeWidth: 2),
                          ),
                          Gap(8),
                          Text('Syncing…'),
                        ],
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.sync_rounded),
                          Gap(8),
                          Text('Sync now'),
                        ],
                      ),
              ),
            ),
          ],

          // ─── About ──────────────────────────────────────────────────────
          _SectionHeader('About'),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('My Calendar'),
            subtitle: const Text('Version 1.0.0 · No ads · No tracking'),
          ),
        ],
      ),
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'Follow system';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  void _pickThemeMode(
      BuildContext context, WidgetRef ref, ThemeMode current) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: ThemeMode.values.map((mode) {
          return RadioListTile<ThemeMode>(
            title: Text(_themeModeLabel(mode)),
            value: mode,
            groupValue: current,
            onChanged: (v) {
              if (v != null) {
                ref.read(themeModeProvider.notifier).state = v;
              }
              Navigator.of(ctx).pop();
            },
          );
        }).toList(),
      ),
    );
  }

  Future<void> _connectGoogle(BuildContext context, WidgetRef ref) async {
    final google = GoogleCalendarService();
    final success = await google.signIn();
    if (!success) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google sign-in failed')),
        );
      }
      return;
    }

    // Fetch and store Google calendars
    final gcals = await google.fetchCalendars();
    await ref.read(calendarsProvider.notifier).addCalendars(gcals);

    // Initial sync
    await ref.read(syncServiceProvider).syncAll();
  }

  Future<void> _disconnectGoogle(
      BuildContext context, WidgetRef ref, GoogleCalendarService google) async {
    await google.signOut();
    // Remove Google calendars from local
    final cals = ref.read(calendarsProvider).value ?? [];
    for (final c in cals.where(
        (c) => c.source == CalendarSource.google)) {
      await ref.read(calendarsProvider.notifier).removeCalendar(c.id);
    }
  }

  Future<void> _connectOutlook(BuildContext context, WidgetRef ref) async {
    final outlook = OutlookService();
    final success = await outlook.signIn();
    if (!success) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Outlook sign-in failed')),
        );
      }
      return;
    }

    final ocals = await outlook.fetchCalendars();
    await ref.read(calendarsProvider.notifier).addCalendars(ocals);
    await ref.read(syncServiceProvider).syncAll();
  }

  Future<void> _disconnectOutlook(
      BuildContext context, WidgetRef ref, OutlookService outlook) async {
    await outlook.signOut();
    final cals = ref.read(calendarsProvider).value ?? [];
    for (final c in cals.where(
        (c) => c.source == CalendarSource.outlook)) {
      await ref.read(calendarsProvider.notifier).removeCalendar(c.id);
    }
  }
}

// ─── Widgets ─────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
      ),
    );
  }
}

class _CalendarTile extends ConsumerWidget {
  final CalendarModel calendar;
  const _CalendarTile({required this.calendar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: calendar.color,
          shape: BoxShape.circle,
        ),
      ),
      title: Text(calendar.name),
      subtitle: Text(calendar.sourceLabel),
      trailing: Switch(
        value: calendar.isVisible,
        onChanged: (_) =>
            ref.read(calendarsProvider.notifier).toggleVisibility(calendar.id),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final bool isConnected;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  const _AccountTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isConnected,
    required this.onConnect,
    required this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: icon,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: isConnected
          ? TextButton(
              onPressed: onDisconnect,
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: const Text('Disconnect'),
            )
          : FilledButton.tonal(
              onPressed: onConnect,
              child: const Text('Connect'),
            ),
    );
  }
}

class _GoogleIcon extends StatelessWidget {
  const _GoogleIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: const BoxDecoration(
        color: Color(0xFF4285F4),
        shape: BoxShape.circle,
      ),
      child: const Center(
        child: Text(
          'G',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}

class _OutlookIcon extends StatelessWidget {
  const _OutlookIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: const BoxDecoration(
        color: Color(0xFF0078D4),
        shape: BoxShape.circle,
      ),
      child: const Center(
        child: Text(
          'O',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
