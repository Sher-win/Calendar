import 'package:flutter/material.dart';

enum CalendarSource { local, google, outlook }

class CalendarModel {
  final String id;
  final String name;
  final Color color;
  final CalendarSource source;
  final bool isVisible;
  final bool isDefault;
  final String? remoteId; // Google/Outlook calendar ID

  const CalendarModel({
    required this.id,
    required this.name,
    required this.color,
    required this.source,
    this.isVisible = true,
    this.isDefault = false,
    this.remoteId,
  });

  CalendarModel copyWith({
    String? id,
    String? name,
    Color? color,
    CalendarSource? source,
    bool? isVisible,
    bool? isDefault,
    String? remoteId,
  }) {
    return CalendarModel(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      source: source ?? this.source,
      isVisible: isVisible ?? this.isVisible,
      isDefault: isDefault ?? this.isDefault,
      remoteId: remoteId ?? this.remoteId,
    );
  }

  String get sourceLabel {
    switch (source) {
      case CalendarSource.google:
        return 'Google';
      case CalendarSource.outlook:
        return 'Outlook';
      case CalendarSource.local:
        return 'My Calendar';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'color': color.value,
      'source': source.name,
      'isVisible': isVisible ? 1 : 0,
      'isDefault': isDefault ? 1 : 0,
      'remoteId': remoteId,
    };
  }

  factory CalendarModel.fromMap(Map<String, dynamic> map) {
    return CalendarModel(
      id: map['id'] as String,
      name: map['name'] as String,
      color: Color(map['color'] as int),
      source: CalendarSource.values.firstWhere(
        (s) => s.name == map['source'],
        orElse: () => CalendarSource.local,
      ),
      isVisible: (map['isVisible'] as int?) == 1,
      isDefault: (map['isDefault'] as int?) == 1,
      remoteId: map['remoteId'] as String?,
    );
  }

  static CalendarModel defaultLocal() => const CalendarModel(
        id: 'local_default',
        name: 'My Calendar',
        color: Color(0xFF4A6CF7),
        source: CalendarSource.local,
        isDefault: true,
      );
}
