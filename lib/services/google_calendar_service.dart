import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as gcal;
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';
import '../theme/app_theme.dart';

/// Wraps Google Sign-In headers for the googleapis client.
class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }
}

class GoogleCalendarService {
  static final GoogleCalendarService _instance =
      GoogleCalendarService._internal();
  factory GoogleCalendarService() => _instance;
  GoogleCalendarService._internal();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [
      'email',
      gcal.CalendarApi.calendarScope,
    ],
  );

  GoogleSignInAccount? _currentUser;
  gcal.CalendarApi? _calendarApi;

  bool get isSignedIn => _currentUser != null;
  String? get userEmail => _currentUser?.email;
  String? get userName => _currentUser?.displayName;

  // ─── Auth ─────────────────────────────────────────────────────────────────────

  Future<bool> signIn() async {
    try {
      _currentUser = await _googleSignIn.signIn();
      if (_currentUser == null) return false;
      await _initCalendarApi();
      return true;
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      return false;
    }
  }

  Future<bool> signInSilently() async {
    try {
      _currentUser = await _googleSignIn.signInSilently();
      if (_currentUser == null) return false;
      await _initCalendarApi();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
    _calendarApi = null;
  }

  Future<void> _initCalendarApi() async {
    if (_currentUser == null) return;
    final headers = await _currentUser!.authHeaders;
    final client = _GoogleAuthClient(headers);
    _calendarApi = gcal.CalendarApi(client);
  }

  Future<void> _ensureApi() async {
    if (_calendarApi == null && _currentUser != null) {
      await _initCalendarApi();
    }
  }

  // ─── Calendars ───────────────────────────────────────────────────────────────

  Future<List<CalendarModel>> fetchCalendars() async {
    await _ensureApi();
    if (_calendarApi == null) return [];

    try {
      final list = await _calendarApi!.calendarList.list();
      final items = list.items ?? [];

      return items.map((item) {
        final colorHex = item.backgroundColor ?? '#4A6CF7';
        return CalendarModel(
          id: 'google_${item.id}',
          name: item.summary ?? 'Google Calendar',
          color: _hexToColor(colorHex),
          source: CalendarSource.google,
          remoteId: item.id,
        );
      }).toList();
    } catch (e) {
      debugPrint('Error fetching Google calendars: $e');
      return [];
    }
  }

  // ─── Events ──────────────────────────────────────────────────────────────────

  Future<List<EventModel>> fetchEvents({
    required String googleCalendarId,
    required String localCalendarId,
    required DateTime from,
    required DateTime to,
  }) async {
    await _ensureApi();
    if (_calendarApi == null) return [];

    try {
      final events = await _calendarApi!.events.list(
        googleCalendarId,
        timeMin: from,
        timeMax: to,
        singleEvents: true,
        orderBy: 'startTime',
        maxResults: 2500,
      );

      final items = events.items ?? [];
      return items
          .where((e) => e.status != 'cancelled')
          .map((e) => _convertEvent(e, localCalendarId))
          .toList();
    } catch (e) {
      debugPrint('Error fetching Google events: $e');
      return [];
    }
  }

  Future<String?> createEvent(
      EventModel event, String googleCalendarId) async {
    await _ensureApi();
    if (_calendarApi == null) return null;

    try {
      final gcalEvent = _toGcalEvent(event);
      final created =
          await _calendarApi!.events.insert(gcalEvent, googleCalendarId);
      return created.id;
    } catch (e) {
      debugPrint('Error creating Google event: $e');
      return null;
    }
  }

  Future<bool> updateEvent(
      EventModel event, String googleCalendarId) async {
    await _ensureApi();
    if (_calendarApi == null || event.remoteId == null) return false;

    try {
      final gcalEvent = _toGcalEvent(event);
      await _calendarApi!.events
          .update(gcalEvent, googleCalendarId, event.remoteId!);
      return true;
    } catch (e) {
      debugPrint('Error updating Google event: $e');
      return false;
    }
  }

  Future<bool> deleteEvent(String remoteId, String googleCalendarId) async {
    await _ensureApi();
    if (_calendarApi == null) return false;

    try {
      await _calendarApi!.events.delete(googleCalendarId, remoteId);
      return true;
    } catch (e) {
      debugPrint('Error deleting Google event: $e');
      return false;
    }
  }

  // ─── Converters ──────────────────────────────────────────────────────────────

  EventModel _convertEvent(gcal.Event e, String localCalendarId) {
    final isAllDay = e.start?.date != null;
    final start = isAllDay
        ? DateTime.parse(e.start!.date!)
        : (e.start?.dateTime ?? DateTime.now());
    final end = isAllDay
        ? DateTime.parse(e.end!.date!)
        : (e.end?.dateTime ?? start.add(const Duration(hours: 1)));

    return EventModel(
      id: 'google_${e.id}',
      title: e.summary ?? '(No title)',
      description: e.description,
      location: e.location,
      startTime: start,
      endTime: end,
      isAllDay: isAllDay,
      color: AppTheme.calendarSourceColors['google']!,
      calendarId: localCalendarId,
      source: EventSource.google,
      remoteId: e.id,
      createdAt: e.created ?? DateTime.now(),
      updatedAt: e.updated ?? DateTime.now(),
    );
  }

  gcal.Event _toGcalEvent(EventModel event) {
    final gcalEvent = gcal.Event();
    gcalEvent.summary = event.title;
    gcalEvent.description = event.description;
    gcalEvent.location = event.location;

    if (event.isAllDay) {
      gcalEvent.start = gcal.EventDateTime()
        ..date = '${event.startTime.year}-'
            '${event.startTime.month.toString().padLeft(2, '0')}-'
            '${event.startTime.day.toString().padLeft(2, '0')}';
      gcalEvent.end = gcal.EventDateTime()
        ..date = '${event.endTime.year}-'
            '${event.endTime.month.toString().padLeft(2, '0')}-'
            '${event.endTime.day.toString().padLeft(2, '0')}';
    } else {
      gcalEvent.start = gcal.EventDateTime()..dateTime = event.startTime;
      gcalEvent.end = gcal.EventDateTime()..dateTime = event.endTime;
    }

    return gcalEvent;
  }

  Color _hexToColor(String hex) {
    final h = hex.replaceAll('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }
}
