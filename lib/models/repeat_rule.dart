import 'package:flutter/material.dart';

enum RepeatFrequency { none, daily, weekly, monthly, yearly, custom }

enum WeekDay { mon, tue, wed, thu, fri, sat, sun }

enum RepeatEndType { never, afterCount, onDate }

class RepeatRule {
  final RepeatFrequency frequency;
  final int interval; // every N days/weeks/months
  final Set<WeekDay> weekDays; // for weekly repeat
  final RepeatEndType endType;
  final int? endAfterCount;
  final DateTime? endDate;

  const RepeatRule({
    this.frequency = RepeatFrequency.none,
    this.interval = 1,
    this.weekDays = const {},
    this.endType = RepeatEndType.never,
    this.endAfterCount,
    this.endDate,
  });

  bool get hasRepeat => frequency != RepeatFrequency.none;

  RepeatRule copyWith({
    RepeatFrequency? frequency,
    int? interval,
    Set<WeekDay>? weekDays,
    RepeatEndType? endType,
    int? endAfterCount,
    DateTime? endDate,
  }) {
    return RepeatRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      weekDays: weekDays ?? this.weekDays,
      endType: endType ?? this.endType,
      endAfterCount: endAfterCount ?? this.endAfterCount,
      endDate: endDate ?? this.endDate,
    );
  }

  String get humanReadable {
    if (frequency == RepeatFrequency.none) return 'Does not repeat';

    String base;
    switch (frequency) {
      case RepeatFrequency.daily:
        base = interval == 1 ? 'Every day' : 'Every $interval days';
      case RepeatFrequency.weekly:
        if (weekDays.isEmpty) {
          base = interval == 1 ? 'Every week' : 'Every $interval weeks';
        } else {
          final dayNames = weekDays.map((d) => _shortDayName(d)).join(', ');
          base = interval == 1
              ? 'Every week on $dayNames'
              : 'Every $interval weeks on $dayNames';
        }
      case RepeatFrequency.monthly:
        base = interval == 1 ? 'Every month' : 'Every $interval months';
      case RepeatFrequency.yearly:
        base = interval == 1 ? 'Every year' : 'Every $interval years';
      default:
        base = 'Custom';
    }

    switch (endType) {
      case RepeatEndType.never:
        return base;
      case RepeatEndType.afterCount:
        return '$base, ${endAfterCount ?? 1} times';
      case RepeatEndType.onDate:
        if (endDate != null) {
          return '$base, until ${endDate!.month}/${endDate!.day}/${endDate!.year}';
        }
        return base;
    }
  }

  String _shortDayName(WeekDay day) {
    switch (day) {
      case WeekDay.mon:
        return 'Mon';
      case WeekDay.tue:
        return 'Tue';
      case WeekDay.wed:
        return 'Wed';
      case WeekDay.thu:
        return 'Thu';
      case WeekDay.fri:
        return 'Fri';
      case WeekDay.sat:
        return 'Sat';
      case WeekDay.sun:
        return 'Sun';
    }
  }

  // ─── Serialization ───────────────────────────────────────────────────────────
  Map<String, dynamic> toMap() {
    return {
      'frequency': frequency.name,
      'interval': interval,
      'weekDays': weekDays.map((d) => d.name).toList(),
      'endType': endType.name,
      'endAfterCount': endAfterCount,
      'endDate': endDate?.toIso8601String(),
    };
  }

  factory RepeatRule.fromMap(Map<String, dynamic> map) {
    return RepeatRule(
      frequency: RepeatFrequency.values.firstWhere(
        (f) => f.name == map['frequency'],
        orElse: () => RepeatFrequency.none,
      ),
      interval: map['interval'] as int? ?? 1,
      weekDays: (map['weekDays'] as List<dynamic>?)
              ?.map((d) =>
                  WeekDay.values.firstWhere((w) => w.name == d as String))
              .toSet() ??
          {},
      endType: RepeatEndType.values.firstWhere(
        (e) => e.name == map['endType'],
        orElse: () => RepeatEndType.never,
      ),
      endAfterCount: map['endAfterCount'] as int?,
      endDate: map['endDate'] != null
          ? DateTime.parse(map['endDate'] as String)
          : null,
    );
  }

  // ─── Common presets ──────────────────────────────────────────────────────────
  static const RepeatRule none = RepeatRule();
  static const RepeatRule daily = RepeatRule(frequency: RepeatFrequency.daily);
  static const RepeatRule weekdays = RepeatRule(
    frequency: RepeatFrequency.weekly,
    weekDays: {WeekDay.mon, WeekDay.tue, WeekDay.wed, WeekDay.thu, WeekDay.fri},
  );
  static const RepeatRule weekly =
      RepeatRule(frequency: RepeatFrequency.weekly);
  static const RepeatRule monthly =
      RepeatRule(frequency: RepeatFrequency.monthly);
  static const RepeatRule yearly =
      RepeatRule(frequency: RepeatFrequency.yearly);

  static List<RepeatRule> get presets =>
      [none, daily, weekdays, weekly, monthly, yearly];

  // Generate occurrence dates for display / storage
  List<DateTime> generateOccurrences(DateTime start, {int max = 365}) {
    if (frequency == RepeatFrequency.none) return [start];

    final List<DateTime> dates = [];
    DateTime current = start;
    int count = 0;

    while (count < max) {
      // Check end conditions
      if (endType == RepeatEndType.afterCount &&
          endAfterCount != null &&
          dates.length >= endAfterCount!) {
        break;
      }
      if (endType == RepeatEndType.onDate &&
          endDate != null &&
          current.isAfter(endDate!)) {
        break;
      }
      if (count > 0 &&
          endType == RepeatEndType.never &&
          current.isAfter(start.add(const Duration(days: 730)))) {
        // Safety: cap at 2 years for "never" ending
        break;
      }

      if (frequency == RepeatFrequency.weekly && weekDays.isNotEmpty) {
        if (_matchesWeekDay(current)) {
          dates.add(current);
        }
      } else {
        dates.add(current);
      }

      current = _nextDate(current);
      count++;
    }

    return dates;
  }

  bool _matchesWeekDay(DateTime date) {
    final map = {
      DateTime.monday: WeekDay.mon,
      DateTime.tuesday: WeekDay.tue,
      DateTime.wednesday: WeekDay.wed,
      DateTime.thursday: WeekDay.thu,
      DateTime.friday: WeekDay.fri,
      DateTime.saturday: WeekDay.sat,
      DateTime.sunday: WeekDay.sun,
    };
    return weekDays.contains(map[date.weekday]);
  }

  DateTime _nextDate(DateTime from) {
    switch (frequency) {
      case RepeatFrequency.daily:
        return from.add(Duration(days: interval));
      case RepeatFrequency.weekly:
        return weekDays.isEmpty
            ? from.add(Duration(days: 7 * interval))
            : from.add(const Duration(days: 1));
      case RepeatFrequency.monthly:
        return DateTime(from.year, from.month + interval, from.day,
            from.hour, from.minute);
      case RepeatFrequency.yearly:
        return DateTime(from.year + interval, from.month, from.day,
            from.hour, from.minute);
      default:
        return from.add(const Duration(days: 1));
    }
  }
}
