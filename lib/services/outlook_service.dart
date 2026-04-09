import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:aad_oauth/aad_oauth.dart';
import 'package:aad_oauth/model/config.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';
import '../theme/app_theme.dart';

/// Microsoft Graph API base URL
const _graphBase = 'https://graph.microsoft.com/v1.0';

/// ⚠️  Replace these with your Azure App Registration credentials.
/// Register at: https://portal.azure.com/#blade/Microsoft_AAD_RegisteredApps
const _tenantId = 'common'; // 'common' supports personal + work accounts
const _clientId = 'YOUR_AZURE_CLIENT_ID';

class OutlookService {
  static final OutlookService _instance = OutlookService._internal();
  factory OutlookService() => _instance;
  OutlookService._internal();

  late final AadOAuth _oauth = AadOAuth(
    Config(
      tenant: _tenantId,
      clientId: _clientId,
      scope: 'openid profile email Calendars.ReadWrite offline_access',
      redirectUri: 'msauth://<YOUR_PACKAGE_NAME>/<YOUR_BASE64_SIGNATURE_HASH>',
    ),
  );

  bool _isSignedIn = false;
  String? _userEmail;
  String? _userName;

  bool get isSignedIn => _isSignedIn;
  String? get userEmail => _userEmail;
  String? get userName => _userName;

  // ─── Auth ─────────────────────────────────────────────────────────────────────

  Future<bool> signIn() async {
    try {
      await _oauth.login();
      _isSignedIn = true;
      await _loadUserInfo();
      return true;
    } catch (e) {
      debugPrint('Outlook sign-in error: $e');
      return false;
    }
  }

  Future<bool> signInSilently() async {
    try {
      final token = await _oauth.getAccessToken();
      if (token == null) return false;
      _isSignedIn = true;
      await _loadUserInfo();
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> signOut() async {
    await _oauth.logout();
    _isSignedIn = false;
    _userEmail = null;
    _userName = null;
  }

  Future<String?> _getToken() async {
    return await _oauth.getAccessToken();
  }

  Future<Map<String, String>> _headers() async {
    final token = await _getToken();
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<void> _loadUserInfo() async {
    try {
      final headers = await _headers();
      final res = await http.get(Uri.parse('$_graphBase/me'), headers: headers);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _userEmail = data['mail'] as String? ?? data['userPrincipalName'] as String?;
        _userName = data['displayName'] as String?;
      }
    } catch (e) {
      debugPrint('Error loading user info: $e');
    }
  }

  // ─── Calendars ───────────────────────────────────────────────────────────────

  Future<List<CalendarModel>> fetchCalendars() async {
    if (!_isSignedIn) return [];

    try {
      final headers = await _headers();
      final res = await http.get(
        Uri.parse('$_graphBase/me/calendars'),
        headers: headers,
      );

      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final items = (data['value'] as List<dynamic>?) ?? [];

      return items.map((item) {
        final colorName = item['color'] as String? ?? 'auto';
        return CalendarModel(
          id: 'outlook_${item['id']}',
          name: item['name'] as String? ?? 'Outlook Calendar',
          color: _outlookColorToFlutter(colorName),
          source: CalendarSource.outlook,
          remoteId: item['id'] as String?,
        );
      }).toList();
    } catch (e) {
      debugPrint('Error fetching Outlook calendars: $e');
      return [];
    }
  }

  // ─── Events ──────────────────────────────────────────────────────────────────

  Future<List<EventModel>> fetchEvents({
    required String outlookCalendarId,
    required String localCalendarId,
    required DateTime from,
    required DateTime to,
  }) async {
    if (!_isSignedIn) return [];

    try {
      final headers = await _headers();
      final startStr = from.toUtc().toIso8601String();
      final endStr = to.toUtc().toIso8601String();

      final res = await http.get(
        Uri.parse(
          '$_graphBase/me/calendars/$outlookCalendarId/calendarView'
          '?\$top=999&startDateTime=$startStr&endDateTime=$endStr'
          '&\$orderby=start/dateTime',
        ),
        headers: headers,
      );

      if (res.statusCode != 200) return [];
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final items = (data['value'] as List<dynamic>?) ?? [];

      return items.map((item) => _convertEvent(item, localCalendarId)).toList();
    } catch (e) {
      debugPrint('Error fetching Outlook events: $e');
      return [];
    }
  }

  Future<String?> createEvent(
      EventModel event, String outlookCalendarId) async {
    if (!_isSignedIn) return null;

    try {
      final headers = await _headers();
      final body = jsonEncode(_toGraphEvent(event));
      final res = await http.post(
        Uri.parse('$_graphBase/me/calendars/$outlookCalendarId/events'),
        headers: headers,
        body: body,
      );

      if (res.statusCode == 201) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return data['id'] as String?;
      }
      return null;
    } catch (e) {
      debugPrint('Error creating Outlook event: $e');
      return null;
    }
  }

  Future<bool> updateEvent(
      EventModel event, String outlookCalendarId) async {
    if (!_isSignedIn || event.remoteId == null) return false;

    try {
      final headers = await _headers();
      final body = jsonEncode(_toGraphEvent(event));
      final res = await http.patch(
        Uri.parse(
            '$_graphBase/me/calendars/$outlookCalendarId/events/${event.remoteId}'),
        headers: headers,
        body: body,
      );
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('Error updating Outlook event: $e');
      return false;
    }
  }

  Future<bool> deleteEvent(
      String remoteId, String outlookCalendarId) async {
    if (!_isSignedIn) return false;

    try {
      final headers = await _headers();
      final res = await http.delete(
        Uri.parse(
            '$_graphBase/me/calendars/$outlookCalendarId/events/$remoteId'),
        headers: headers,
      );
      return res.statusCode == 204;
    } catch (e) {
      debugPrint('Error deleting Outlook event: $e');
      return false;
    }
  }

  // ─── Converters ──────────────────────────────────────────────────────────────

  EventModel _convertEvent(
      Map<String, dynamic> item, String localCalendarId) {
    final isAllDay = item['isAllDay'] as bool? ?? false;

    DateTime parseDate(Map<String, dynamic>? dt) {
      if (dt == null) return DateTime.now();
      final raw = dt['dateTime'] as String? ?? dt['date'] as String? ?? '';
      return DateTime.parse(raw);
    }

    final start = parseDate(item['start'] as Map<String, dynamic>?);
    final end = parseDate(item['end'] as Map<String, dynamic>?);

    return EventModel(
      id: 'outlook_${item['id']}',
      title: item['subject'] as String? ?? '(No title)',
      description: (item['body'] as Map<String, dynamic>?)?['content'] as String?,
      location:
          (item['location'] as Map<String, dynamic>?)?['displayName'] as String?,
      startTime: start,
      endTime: end,
      isAllDay: isAllDay,
      color: AppTheme.calendarSourceColors['outlook']!,
      calendarId: localCalendarId,
      source: EventSource.outlook,
      remoteId: item['id'] as String?,
      createdAt: item['createdDateTime'] != null
          ? DateTime.parse(item['createdDateTime'] as String)
          : DateTime.now(),
      updatedAt: item['lastModifiedDateTime'] != null
          ? DateTime.parse(item['lastModifiedDateTime'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> _toGraphEvent(EventModel event) {
    String formatDt(DateTime dt) => dt.toUtc().toIso8601String();

    return {
      'subject': event.title,
      'body': {
        'contentType': 'text',
        'content': event.description ?? '',
      },
      'start': {
        'dateTime': formatDt(event.startTime),
        'timeZone': 'UTC',
      },
      'end': {
        'dateTime': formatDt(event.endTime),
        'timeZone': 'UTC',
      },
      'location': {
        'displayName': event.location ?? '',
      },
      'isAllDay': event.isAllDay,
    };
  }

  Color _outlookColorToFlutter(String colorName) {
    const map = {
      'lightBlue': Color(0xFF0891B2),
      'lightGreen': Color(0xFF16A34A),
      'lightOrange': Color(0xFFEA580C),
      'lightGray': Color(0xFF6B7280),
      'lightYellow': Color(0xFFD97706),
      'lightTeal': Color(0xFF0F766E),
      'lightPink': Color(0xFFDB2777),
      'lightRed': Color(0xFFDC2626),
    };
    return map[colorName] ?? AppTheme.calendarSourceColors['outlook']!;
  }
}
