import 'dart:convert';
import 'package:flutter/material.dart';
import 'repeat_rule.dart';

enum EventSource { local, google, outlook }

class EventModel {
  final String id;
  final String title;
  final String? description;
  final String? location;
  final DateTime startTime;
  final DateTime endTime;
  final bool isAllDay;
  final Color color;
  final String calendarId;
  final EventSource source;
  final String? remoteId; // Google/Outlook event ID
  final RepeatRule repeatRule;
  final String? repeatGroupId; // Links recurring event instances
  final List<DateTime> reminders; // minutes before event
  final bool isCancelled;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventModel({
    required this.id,
    required this.title,
    this.description,
    this.location,
    required this.startTime,
    required this.endTime,
    this.isAllDay = false,
    required this.color,
    required this.calendarId,
    this.source = EventSource.local,
    this.remoteId,
    this.repeatRule = const RepeatRule(),
    this.repeatGroupId,
    this.reminders = const [],
    this.isCancelled = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Duration get duration => endTime.difference(startTime);

  bool get isMultiDay => !isSameDay(startTime, endTime);

  bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool occursOn(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    return startTime.isBefore(dayEnd) && endTime.isAfter(dayStart);
  }

  EventModel copyWith({
    String? id,
    String? title,
    String? description,
    String? location,
    DateTime? startTime,
    DateTime? endTime,
    bool? isAllDay,
    Color? color,
    String? calendarId,
    EventSource? source,
    String? remoteId,
    RepeatRule? repeatRule,
    String? repeatGroupId,
    List<DateTime>? reminders,
    bool? isCancelled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isAllDay: isAllDay ?? this.isAllDay,
      color: color ?? this.color,
      calendarId: calendarId ?? this.calendarId,
      source: source ?? this.source,
      remoteId: remoteId ?? this.remoteId,
      repeatRule: repeatRule ?? this.repeatRule,
      repeatGroupId: repeatGroupId ?? this.repeatGroupId,
      reminders: reminders ?? this.reminders,
      isCancelled: isCancelled ?? this.isCancelled,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ─── Serialization ───────────────────────────────────────────────────────────
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'location': location,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime.toIso8601String(),
      'isAllDay': isAllDay ? 1 : 0,
      'color': color.value,
      'calendarId': calendarId,
      'source': source.name,
      'remoteId': remoteId,
      'repeatRule': jsonEncode(repeatRule.toMap()),
      'repeatGroupId': repeatGroupId,
      'reminders': jsonEncode(reminders.map((r) => r.toIso8601String()).toList()),
      'isCancelled': isCancelled ? 1 : 0,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory EventModel.fromMap(Map<String, dynamic> map) {
    final remindersRaw =
        jsonDecode(map['reminders'] as String? ?? '[]') as List<dynamic>;

    return EventModel(
      id: map['id'] as String,
      title: map['title'] as String,
      description: map['description'] as String?,
      location: map['location'] as String?,
      startTime: DateTime.parse(map['startTime'] as String),
      endTime: DateTime.parse(map['endTime'] as String),
      isAllDay: (map['isAllDay'] as int?) == 1,
      color: Color(map['color'] as int),
      calendarId: map['calendarId'] as String,
      source: EventSource.values.firstWhere(
        (s) => s.name == map['source'],
        orElse: () => EventSource.local,
      ),
      remoteId: map['remoteId'] as String?,
      repeatRule: RepeatRule.fromMap(
        jsonDecode(map['repeatRule'] as String? ?? '{}')
            as Map<String, dynamic>,
      ),
      repeatGroupId: map['repeatGroupId'] as String?,
      reminders:
          remindersRaw.map((r) => DateTime.parse(r as String)).toList(),
      isCancelled: (map['isCancelled'] as int?) == 1,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }
}
