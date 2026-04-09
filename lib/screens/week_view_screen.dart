import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../providers/events_provider.dart';
import 'event_detail_screen.dart';
import 'add_event_screen.dart';

class WeekViewScreen extends ConsumerStatefulWidget {
  const WeekViewScreen({super.key});

  @override
  ConsumerState<WeekViewScreen> createState() => _WeekViewScreenState();
}

class _WeekViewScreenState extends ConsumerState<WeekViewScreen> {
  late DateTime _weekStart;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _weekStart = _getWeekStart(now);
    _pageController = PageController(initialPage: 500);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  DateTime _getWeekStart(DateTime date) {
    return date.subtract(Duration(days: date.weekday - 1));
  }

  DateTime _weekStartForPage(int page) {
    final diff = page - 500;
    return _weekStart.add(Duration(days: diff * 7));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Week of ${DateFormat('MMM d').format(_weekStart)}',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _weekStart = _getWeekStart(DateTime.now()));
              _pageController.jumpToPage(500);
            },
            child: const Text('Today'),
          ),
        ],
      ),
      body: Column(
        children: [
          // ─── Day header strip ────────────────────────────────────────────
          _DayHeaderStrip(weekStart: _weekStart),

          // ─── Week pages ──────────────────────────────────────────────────
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (page) {
                setState(() => _weekStart = _weekStartForPage(page));
              },
              itemBuilder: (ctx, page) {
                final weekStart = _weekStartForPage(page);
                return _WeekGrid(weekStart: weekStart);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AddEventScreen(initialDate: DateTime.now()),
          ),
        ),
        child: const Icon(Icons.add_rounded),
      ),
    );
  }
}

class _DayHeaderStrip extends StatelessWidget {
  final DateTime weekStart;
  const _DayHeaderStrip({required this.weekStart});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withOpacity(0.2),
          ),
        ),
      ),
      child: Row(
        children: List.generate(7, (i) {
          final day = weekStart.add(Duration(days: i));
          final isToday = day.year == today.year &&
              day.month == today.month &&
              day.day == today.day;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Text(
                    DateFormat('E').format(day),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                  const Gap(4),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isToday
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '${day.day}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isToday
                              ? theme.colorScheme.onPrimary
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _WeekGrid extends ConsumerWidget {
  final DateTime weekStart;
  const _WeekGrid({required this.weekStart});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allEvents = ref.watch(eventsProvider).value ?? [];
    final theme = Theme.of(context);

    // Build events for each day
    final days = List.generate(
      7,
      (i) => weekStart.add(Duration(days: i)),
    );

    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Time column
          SizedBox(
            width: 48,
            child: Column(
              children: List.generate(24, (h) {
                return SizedBox(
                  height: 56,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8, top: 4),
                      child: Text(
                        DateFormat('h a').format(
                          DateTime(2000, 1, 1, h),
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.4),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Day columns
          ...days.map((day) {
            final dayEvents = allEvents
                .where((e) => !e.isAllDay && e.occursOn(day))
                .toList();

            return Expanded(
              child: Stack(
                children: [
                  // Hour grid lines
                  Column(
                    children: List.generate(
                      24,
                      (_) => Container(
                        height: 56,
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: theme.colorScheme.outline.withOpacity(0.1),
                            ),
                            left: BorderSide(
                              color: theme.colorScheme.outline.withOpacity(0.1),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Events
                  ...dayEvents.map((e) => _positionedEvent(e, context)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _positionedEvent(EventModel event, BuildContext context) {
    final startHour =
        event.startTime.hour + event.startTime.minute / 60.0;
    final endHour =
        event.endTime.hour + event.endTime.minute / 60.0;
    final top = startHour * 56;
    final height = (endHour - startHour) * 56;

    return Positioned(
      top: top,
      left: 1,
      right: 1,
      height: height.clamp(20.0, double.infinity),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EventDetailScreen(event: event),
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: event.color.withOpacity(0.8),
            borderRadius: BorderRadius.circular(4),
          ),
          padding: const EdgeInsets.all(2),
          child: Text(
            event.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
