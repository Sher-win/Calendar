import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';

class LocalDbService {
  static final LocalDbService _instance = LocalDbService._internal();
  factory LocalDbService() => _instance;
  LocalDbService._internal();

  Database? _db;

  Future<Database> get db async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'my_calendar.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE events (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        location TEXT,
        startTime TEXT NOT NULL,
        endTime TEXT NOT NULL,
        isAllDay INTEGER NOT NULL DEFAULT 0,
        color INTEGER NOT NULL,
        calendarId TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT 'local',
        remoteId TEXT,
        repeatRule TEXT,
        repeatGroupId TEXT,
        reminders TEXT,
        isCancelled INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE calendars (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color INTEGER NOT NULL,
        source TEXT NOT NULL DEFAULT 'local',
        isVisible INTEGER NOT NULL DEFAULT 1,
        isDefault INTEGER NOT NULL DEFAULT 0,
        remoteId TEXT
      )
    ''');

    // Insert default local calendar
    final defaultCal = CalendarModel.defaultLocal();
    await db.insert('calendars', defaultCal.toMap());
  }

  // ─── Calendars ───────────────────────────────────────────────────────────────

  Future<List<CalendarModel>> getCalendars() async {
    final d = await db;
    final rows = await d.query('calendars');
    return rows.map(CalendarModel.fromMap).toList();
  }

  Future<void> upsertCalendar(CalendarModel calendar) async {
    final d = await db;
    await d.insert(
      'calendars',
      calendar.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCalendar(String id) async {
    final d = await db;
    await d.delete('calendars', where: 'id = ?', whereArgs: [id]);
    await d.delete('events', where: 'calendarId = ?', whereArgs: [id]);
  }

  // ─── Events ──────────────────────────────────────────────────────────────────

  Future<List<EventModel>> getEventsInRange(
      DateTime start, DateTime end) async {
    final d = await db;
    final rows = await d.query(
      'events',
      where:
          'startTime < ? AND endTime > ? AND isCancelled = 0',
      whereArgs: [end.toIso8601String(), start.toIso8601String()],
      orderBy: 'startTime ASC',
    );
    return rows.map(EventModel.fromMap).toList();
  }

  Future<List<EventModel>> getAllEvents() async {
    final d = await db;
    final rows = await d.query('events',
        where: 'isCancelled = 0', orderBy: 'startTime ASC');
    return rows.map(EventModel.fromMap).toList();
  }

  Future<EventModel?> getEvent(String id) async {
    final d = await db;
    final rows = await d.query('events', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return EventModel.fromMap(rows.first);
  }

  Future<void> upsertEvent(EventModel event) async {
    final d = await db;
    await d.insert(
      'events',
      event.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertEvents(List<EventModel> events) async {
    final d = await db;
    final batch = d.batch();
    for (final e in events) {
      batch.insert('events', e.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteEvent(String id) async {
    final d = await db;
    await d.delete('events', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteEventsByRemoteId(String remoteId) async {
    final d = await db;
    await d.delete('events', where: 'remoteId = ?', whereArgs: [remoteId]);
  }

  Future<void> deleteEventsByCalendar(String calendarId) async {
    final d = await db;
    await d.delete('events', where: 'calendarId = ?', whereArgs: [calendarId]);
  }

  Future<List<EventModel>> searchEvents(String query) async {
    final d = await db;
    final rows = await d.query(
      'events',
      where: '(title LIKE ? OR description LIKE ?) AND isCancelled = 0',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'startTime ASC',
    );
    return rows.map(EventModel.fromMap).toList();
  }
}
