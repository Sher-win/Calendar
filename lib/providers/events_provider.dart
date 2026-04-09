import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';
import '../services/local_db_service.dart';
import '../services/google_calendar_service.dart';
import '../services/outlook_service.dart';

// ─── Providers ───────────────────────────────────────────────────────────────

final selectedDateProvider = StateProvider<DateTime>((ref) => DateTime.now());

final viewModeProvider = StateProvider<CalendarViewMode>(
    (ref) => CalendarViewMode.month);

final eventsProvider =
    AsyncNotifierProvider<EventsNotifier, List<EventModel>>(
        EventsNotifier.new);

final calendarsProvider =
    AsyncNotifierProvider<CalendarsNotifier, List<CalendarModel>>(
        CalendarsNotifier.new);

final syncStatusProvider =
    StateProvider<SyncStatus>((ref) => SyncStatus.idle);

// ─── Enums ───────────────────────────────────────────────────────────────────

enum CalendarViewMode { month, week, day, agenda }

enum SyncStatus { idle, syncing, success, error }

// ─── Events Notifier ─────────────────────────────────────────────────────────

class EventsNotifier extends AsyncNotifier<List<EventModel>> {
  final _db = LocalDbService();
  final _uuid = const Uuid();

  @override
  Future<List<EventModel>> build() async {
    return _db.getAllEvents();
  }

  Future<List<EventModel>> getEventsForDay(DateTime day) async {
    final allEvents = state.value ?? [];
    return allEvents.where((e) => e.occursOn(day)).toList()
      ..sort((a, b) {
        if (a.isAllDay && !b.isAllDay) return -1;
        if (!a.isAllDay && b.isAllDay) return 1;
        return a.startTime.compareTo(b.startTime);
      });
  }

  Map<DateTime, List<EventModel>> getEventsGroupedByDay(
      DateTime from, DateTime to) {
    final allEvents = state.value ?? [];
    final Map<DateTime, List<EventModel>> grouped = {};

    for (var day = from;
        day.isBefore(to);
        day = day.add(const Duration(days: 1))) {
      final dayKey = DateTime(day.year, day.month, day.day);
      grouped[dayKey] = allEvents.where((e) => e.occursOn(dayKey)).toList()
        ..sort((a, b) {
          if (a.isAllDay && !b.isAllDay) return -1;
          if (!a.isAllDay && b.isAllDay) return 1;
          return a.startTime.compareTo(b.startTime);
        });
    }
    return grouped;
  }

  Future<void> addEvent(EventModel event) async {
    final now = DateTime.now();
    final newEvent = event.copyWith(
      id: event.id.isEmpty ? _uuid.v4() : event.id,
      createdAt: now,
      updatedAt: now,
    );
    await _db.upsertEvent(newEvent);
    await _refresh();
  }

  Future<void> updateEvent(EventModel event) async {
    final updated = event.copyWith(updatedAt: DateTime.now());
    await _db.upsertEvent(updated);
    await _refresh();
  }

  Future<void> deleteEvent(String id,
      {bool deleteAll = false, String? repeatGroupId}) async {
    if (deleteAll && repeatGroupId != null) {
      // Delete all events in the recurring series
      final all = state.value ?? [];
      final ids =
          all.where((e) => e.repeatGroupId == repeatGroupId).map((e) => e.id);
      for (final eid in ids) {
        await _db.deleteEvent(eid);
      }
    } else {
      await _db.deleteEvent(id);
    }
    await _refresh();
  }

  Future<void> importEvents(List<EventModel> events) async {
    await _db.upsertEvents(events);
    await _refresh();
  }

  Future<List<EventModel>> search(String query) async {
    return _db.searchEvents(query);
  }

  Future<void> _refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _db.getAllEvents());
  }
}

// ─── Calendars Notifier ──────────────────────────────────────────────────────

class CalendarsNotifier extends AsyncNotifier<List<CalendarModel>> {
  final _db = LocalDbService();
  final _uuid = const Uuid();

  @override
  Future<List<CalendarModel>> build() async {
    return _db.getCalendars();
  }

  Future<void> toggleVisibility(String id) async {
    final cals = state.value ?? [];
    final cal = cals.firstWhere((c) => c.id == id);
    final updated = cal.copyWith(isVisible: !cal.isVisible);
    await _db.upsertCalendar(updated);
    await _refresh();
  }

  Future<void> updateCalendar(CalendarModel calendar) async {
    await _db.upsertCalendar(calendar);
    await _refresh();
  }

  Future<void> addCalendars(List<CalendarModel> calendars) async {
    for (final c in calendars) {
      await _db.upsertCalendar(c);
    }
    await _refresh();
  }

  Future<void> removeCalendar(String id) async {
    await _db.deleteCalendar(id);
    await _refresh();
  }

  Future<void> _refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _db.getCalendars());
  }
}

// ─── Sync logic ───────────────────────────────────────────────────────────────

class SyncService {
  final Ref _ref;
  final _google = GoogleCalendarService();
  final _outlook = OutlookService();

  SyncService(this._ref);

  Future<void> syncAll() async {
    _ref.read(syncStatusProvider.notifier).state = SyncStatus.syncing;
    try {
      final calendars = _ref.read(calendarsProvider).value ?? [];

      final now = DateTime.now();
      final from = now.subtract(const Duration(days: 30));
      final to = now.add(const Duration(days: 365));

      final List<EventModel> allRemoteEvents = [];

      // Sync Google calendars
      if (_google.isSignedIn) {
        for (final cal in calendars.where(
            (c) => c.source == CalendarSource.google && c.isVisible)) {
          final events = await _google.fetchEvents(
            googleCalendarId: cal.remoteId!,
            localCalendarId: cal.id,
            from: from,
            to: to,
          );
          allRemoteEvents.addAll(events);
        }
      }

      // Sync Outlook calendars
      if (_outlook.isSignedIn) {
        for (final cal in calendars.where(
            (c) => c.source == CalendarSource.outlook && c.isVisible)) {
          final events = await _outlook.fetchEvents(
            outlookCalendarId: cal.remoteId!,
            localCalendarId: cal.id,
            from: from,
            to: to,
          );
          allRemoteEvents.addAll(events);
        }
      }

      await _ref
          .read(eventsProvider.notifier)
          .importEvents(allRemoteEvents);

      _ref.read(syncStatusProvider.notifier).state = SyncStatus.success;
    } catch (e) {
      debugPrint('Sync error: $e');
      _ref.read(syncStatusProvider.notifier).state = SyncStatus.error;
    }
  }
}

final syncServiceProvider = Provider((ref) => SyncService(ref));
