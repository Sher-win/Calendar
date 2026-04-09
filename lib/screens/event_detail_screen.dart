import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../providers/events_provider.dart';
import 'add_event_screen.dart';

class EventDetailScreen extends ConsumerWidget {
  final EventModel event;

  const EventDetailScreen({super.key, required this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = event.color;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: color.withOpacity(0.1),
        leading: const CloseButton(),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => _edit(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── Color header ────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              border: Border(
                bottom: BorderSide(color: color.withOpacity(0.2)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Source badge
                if (event.source != EventSource.local)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: event.source == EventSource.google
                          ? const Color(0xFF4285F4)
                          : const Color(0xFF0078D4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      event.source == EventSource.google
                          ? 'Google Calendar'
                          : 'Outlook',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 11),
                    ),
                  ),

                const Gap(8),

                // Title
                Text(
                  event.title,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),

                const Gap(12),

                // Time
                _InfoRow(
                  icon: Icons.schedule_rounded,
                  color: color,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.isAllDay
                            ? 'All day'
                            : '${DateFormat('h:mm a').format(event.startTime)} – '
                                '${DateFormat('h:mm a').format(event.endTime)}',
                        style: theme.textTheme.bodyLarge,
                      ),
                      Text(
                        DateFormat('EEEE, MMMM d, y').format(event.startTime),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                      if (!event.isAllDay)
                        Text(
                          _formatDuration(event.duration),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ─── Details ─────────────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                // Repeat
                if (event.repeatRule.hasRepeat)
                  _InfoRow(
                    icon: Icons.repeat_rounded,
                    color: color,
                    child: Text(event.repeatRule.humanReadable),
                  ),

                // Location
                if (event.location != null && event.location!.isNotEmpty)
                  _InfoRow(
                    icon: Icons.location_on_rounded,
                    color: color,
                    child: Text(event.location!),
                  ),

                // Description
                if (event.description != null &&
                    event.description!.isNotEmpty)
                  _InfoRow(
                    icon: Icons.notes_rounded,
                    color: color,
                    child: Text(event.description!),
                  ),

                // Metadata
                const Gap(24),
                Divider(color: theme.colorScheme.outline.withOpacity(0.3)),
                const Gap(8),
                Text(
                  'Created ${DateFormat('MMM d, y').format(event.createdAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _edit(BuildContext context, WidgetRef ref) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEventScreen(eventToEdit: event),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text(
          event.repeatRule.hasRepeat
              ? 'Delete just this event or all events in the series?'
              : 'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          if (event.repeatRule.hasRepeat)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('This event'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(event.repeatRule.hasRepeat ? 'All events' : 'Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      await ref.read(eventsProvider.notifier).deleteEvent(
            event.id,
            deleteAll: event.repeatRule.hasRepeat,
            repeatGroupId: event.repeatGroupId,
          );
      Navigator.of(context).pop();
    }
  }

  String _formatDuration(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Widget child;

  const _InfoRow({
    required this.icon,
    required this.color,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const Gap(16),
          Expanded(child: child),
        ],
      ),
    );
  }
}
