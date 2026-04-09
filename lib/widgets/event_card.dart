import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';

class EventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool compact;

  const EventCard({
    super.key,
    required this.event,
    this.onTap,
    this.onLongPress,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = event.color;
    final bgColor = color.withOpacity(0.12);
    final borderColor = color.withOpacity(0.4);

    if (compact) return _buildCompact(theme, color, bgColor);
    return _buildFull(theme, color, bgColor, borderColor);
  }

  Widget _buildCompact(ThemeData theme, Color color, Color bgColor) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: event.isAllDay ? color : bgColor,
          borderRadius: BorderRadius.circular(4),
          border: Border(
            left: BorderSide(color: color, width: 3),
          ),
        ),
        child: Text(
          event.title,
          style: theme.textTheme.labelSmall?.copyWith(
            color: event.isAllDay ? Colors.white : color,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildFull(
      ThemeData theme, Color color, Color bgColor, Color borderColor) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              // Color accent strip
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title row
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              event.title,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (event.repeatRule.hasRepeat) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.repeat_rounded,
                              size: 14,
                              color: color,
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 4),

                      // Time
                      Row(
                        children: [
                          Icon(
                            event.isAllDay
                                ? Icons.event_rounded
                                : Icons.schedule_rounded,
                            size: 14,
                            color:
                                theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTime(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withOpacity(0.6),
                            ),
                          ),
                        ],
                      ),

                      // Location
                      if (event.location != null &&
                          event.location!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 14,
                              color: theme.colorScheme.onSurface
                                  .withOpacity(0.6),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                event.location!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface
                                      .withOpacity(0.6),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Source badge
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _SourceBadge(source: event.source),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime() {
    if (event.isAllDay) return 'All day';
    final fmt = DateFormat('h:mm a');
    final start = fmt.format(event.startTime);
    final end = fmt.format(event.endTime);
    return '$start – $end';
  }
}

class _SourceBadge extends StatelessWidget {
  final EventSource source;
  const _SourceBadge({required this.source});

  @override
  Widget build(BuildContext context) {
    switch (source) {
      case EventSource.google:
        return const _IconBadge(
          label: 'G',
          color: Color(0xFF4285F4),
        );
      case EventSource.outlook:
        return const _IconBadge(
          label: 'O',
          color: Color(0xFF0078D4),
        );
      case EventSource.local:
        return const SizedBox.shrink();
    }
  }
}

class _IconBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _IconBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
