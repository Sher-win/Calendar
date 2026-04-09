import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import '../models/event_model.dart';
import '../providers/events_provider.dart';
import '../widgets/event_card.dart';
import 'add_event_screen.dart';
import 'event_detail_screen.dart';
import 'settings_screen.dart';
import 'week_view_screen.dart';
import 'search_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  final PageController _pageController = PageController();
  int _navIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedDate = ref.watch(selectedDateProvider);
    final syncStatus = ref.watch(syncStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          DateFormat('MMMM y').format(selectedDate),
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        actions: [
          // Sync indicator
          if (syncStatus == SyncStatus.syncing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),

          // Search
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SearchScreen()),
            ),
          ),

          // Settings
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ─── Calendar ─────────────────────────────────────────────────────
          _buildCalendar(selectedDate),

          // ─── View toggle ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  DateFormat('EEEE, MMMM d').format(selectedDate),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const Spacer(),
                SegmentedButton<CalendarFormat>(
                  segments: const [
                    ButtonSegment(
                      value: CalendarFormat.month,
                      icon: Icon(Icons.calendar_month_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: CalendarFormat.week,
                      icon: Icon(Icons.view_week_rounded, size: 16),
                    ),
                  ],
                  selected: {_calendarFormat},
                  onSelectionChanged: (s) =>
                      setState(() => _calendarFormat = s.first),
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity(horizontal: -2, vertical: -2),
                  ),
                ),
              ],
            ),
          ),

          // ─── Events list ──────────────────────────────────────────────────
          Expanded(
            child: _EventsList(selectedDate: selectedDate),
          ),
        ],
      ),

      // ─── FAB ──────────────────────────────────────────────────────────────
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addEvent(selectedDate),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Event'),
      ),

      // ─── Bottom Nav ───────────────────────────────────────────────────────
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) {
          setState(() => _navIndex = i);
          if (i == 0) {
            // Today
            ref.read(selectedDateProvider.notifier).state = DateTime.now();
          } else if (i == 1) {
            // Week view
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const WeekViewScreen()),
            );
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_rounded),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.view_week_rounded),
            label: 'Week',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_rounded),
            label: 'Agenda',
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(DateTime selectedDate) {
    final events = ref.watch(eventsProvider).value ?? [];

    return TableCalendar<EventModel>(
      firstDay: DateTime(2020),
      lastDay: DateTime(2035),
      focusedDay: selectedDate,
      calendarFormat: _calendarFormat,
      selectedDayPredicate: (day) => isSameDay(day, selectedDate),
      eventLoader: (day) =>
          events.where((e) => e.occursOn(day)).take(3).toList(),
      onDaySelected: (selected, focused) {
        ref.read(selectedDateProvider.notifier).state = selected;
      },
      onFormatChanged: (fmt) => setState(() => _calendarFormat = fmt),
      onPageChanged: (day) {
        ref.read(selectedDateProvider.notifier).state = day;
      },
      calendarStyle: CalendarStyle(
        markerDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
        ),
        selectedDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
        ),
        todayDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        todayTextStyle: TextStyle(
          color: Theme.of(context).colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.bold,
        ),
        markersMaxCount: 3,
      ),
      headerVisible: false,
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        weekendStyle: TextStyle(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.8),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      calendarBuilders: CalendarBuilders(
        markerBuilder: (ctx, day, events) {
          if (events.isEmpty) return null;
          return Positioned(
            bottom: 2,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: events.take(3).map((e) {
                return Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: (e as EventModel).color,
                    shape: BoxShape.circle,
                  ),
                );
              }).toList(),
            ),
          );
        },
      ),
    );
  }

  void _addEvent(DateTime date) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddEventScreen(initialDate: date),
      ),
    );
  }
}

// ─── Events list for selected day ────────────────────────────────────────────

class _EventsList extends ConsumerWidget {
  final DateTime selectedDate;
  const _EventsList({required this.selectedDate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(eventsProvider);
    final theme = Theme.of(context);

    return eventsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) =>
          Center(child: Text('Error loading events: $e')),
      data: (allEvents) {
        final dayEvents = allEvents
            .where((e) => e.occursOn(selectedDate))
            .toList()
          ..sort((a, b) {
            if (a.isAllDay && !b.isAllDay) return -1;
            if (!a.isAllDay && b.isAllDay) return 1;
            return a.startTime.compareTo(b.startTime);
          });

        if (dayEvents.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 64,
                  color: theme.colorScheme.outline.withOpacity(0.4),
                ),
                const Gap(12),
                Text(
                  'No events today',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: dayEvents.length,
          padding: const EdgeInsets.only(bottom: 100),
          itemBuilder: (ctx, i) => EventCard(
            event: dayEvents[i],
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EventDetailScreen(event: dayEvents[i]),
              ),
            ),
          ),
        );
      },
    );
  }
}
