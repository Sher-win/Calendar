import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/event_model.dart';
import '../models/calendar_model.dart';
import '../models/repeat_rule.dart';
import '../providers/events_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/color_picker_widget.dart';
import '../widgets/repeat_picker_widget.dart';

class AddEventScreen extends ConsumerStatefulWidget {
  final DateTime? initialDate;
  final EventModel? eventToEdit;

  const AddEventScreen({super.key, this.initialDate, this.eventToEdit});

  @override
  ConsumerState<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends ConsumerState<AddEventScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _locationController = TextEditingController();

  late DateTime _startTime;
  late DateTime _endTime;
  late bool _isAllDay;
  late Color _color;
  late String _calendarId;
  late RepeatRule _repeatRule;
  List<int> _reminderMinutes = [10]; // default 10 min reminder

  bool get _isEditing => widget.eventToEdit != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final baseDate = widget.initialDate ?? now;

    if (_isEditing) {
      final e = widget.eventToEdit!;
      _titleController.text = e.title;
      _descController.text = e.description ?? '';
      _locationController.text = e.location ?? '';
      _startTime = e.startTime;
      _endTime = e.endTime;
      _isAllDay = e.isAllDay;
      _color = e.color;
      _calendarId = e.calendarId;
      _repeatRule = e.repeatRule;
    } else {
      // Snap to next hour
      final nextHour = DateTime(
          baseDate.year, baseDate.month, baseDate.day, now.hour + 1);
      _startTime = nextHour;
      _endTime = nextHour.add(const Duration(hours: 1));
      _isAllDay = false;
      _color = AppTheme.eventColors.first;
      _calendarId = 'local_default';
      _repeatRule = RepeatRule.none;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a title')),
      );
      return;
    }

    final now = DateTime.now();
    final event = EventModel(
      id: _isEditing ? widget.eventToEdit!.id : const Uuid().v4(),
      title: _titleController.text.trim(),
      description: _descController.text.trim().isEmpty
          ? null
          : _descController.text.trim(),
      location: _locationController.text.trim().isEmpty
          ? null
          : _locationController.text.trim(),
      startTime: _startTime,
      endTime: _endTime,
      isAllDay: _isAllDay,
      color: _color,
      calendarId: _calendarId,
      repeatRule: _repeatRule,
      createdAt: _isEditing ? widget.eventToEdit!.createdAt : now,
      updatedAt: now,
    );

    if (_isEditing) {
      await ref.read(eventsProvider.notifier).updateEvent(event);
    } else {
      await ref.read(eventsProvider.notifier).addEvent(event);
    }

    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calendars = ref.watch(calendarsProvider).value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Event' : 'New Event'),
        actions: [
          FilledButton(
            onPressed: _save,
            child: const Text('Save'),
          ),
          const Gap(8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ─── Title ────────────────────────────────────────────────────────
          TextField(
            controller: _titleController,
            autofocus: !_isEditing,
            style: theme.textTheme.titleLarge,
            decoration: const InputDecoration(
              hintText: 'Event title',
              prefixIcon: Icon(Icons.title_rounded),
            ),
          ),

          const Gap(12),

          // ─── All day toggle ───────────────────────────────────────────────
          _SectionCard(
            children: [
              SwitchListTile(
                title: const Text('All day'),
                value: _isAllDay,
                onChanged: (v) => setState(() {
                  _isAllDay = v;
                  if (v) {
                    _startTime = DateTime(
                        _startTime.year, _startTime.month, _startTime.day);
                    _endTime = _startTime;
                  }
                }),
                secondary: const Icon(Icons.wb_sunny_rounded),
                contentPadding: EdgeInsets.zero,
              ),

              // Start time
              ListTile(
                leading: const Icon(Icons.play_arrow_rounded),
                title: const Text('Start'),
                subtitle: Text(_formatDateTime(_startTime)),
                contentPadding: EdgeInsets.zero,
                onTap: () => _pickDateTime(isStart: true),
              ),

              // End time
              ListTile(
                leading: const Icon(Icons.stop_rounded),
                title: const Text('End'),
                subtitle: Text(_formatDateTime(_endTime)),
                contentPadding: EdgeInsets.zero,
                onTap: () => _pickDateTime(isStart: false),
              ),
            ],
          ),

          const Gap(12),

          // ─── Repeat ───────────────────────────────────────────────────────
          _SectionCard(
            children: [
              ListTile(
                leading: const Icon(Icons.repeat_rounded),
                title: const Text('Repeat'),
                subtitle: Text(_repeatRule.humanReadable),
                contentPadding: EdgeInsets.zero,
                onTap: _showRepeatPicker,
              ),
            ],
          ),

          const Gap(12),

          // ─── Reminders ────────────────────────────────────────────────────
          _SectionCard(
            children: [
              ..._reminderMinutes.asMap().entries.map((entry) {
                final idx = entry.key;
                final mins = entry.value;
                return ListTile(
                  leading: const Icon(Icons.notifications_rounded),
                  title: Text(_formatReminder(mins)),
                  contentPadding: EdgeInsets.zero,
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(
                        () => _reminderMinutes.removeAt(idx)),
                  ),
                  onTap: () => _changeReminder(idx),
                );
              }),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add reminder'),
                onPressed: _addReminder,
              ),
            ],
          ),

          const Gap(12),

          // ─── Color ────────────────────────────────────────────────────────
          _SectionCard(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.palette_rounded),
                        const Gap(16),
                        Text('Color',
                            style: theme.textTheme.bodyLarge),
                      ],
                    ),
                    const Gap(12),
                    EventColorPicker(
                      selected: _color,
                      onChanged: (c) => setState(() => _color = c),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Gap(12),

          // ─── Calendar selector ────────────────────────────────────────────
          if (calendars.length > 1)
            _SectionCard(
              children: [
                DropdownButtonFormField<String>(
                  value: _calendarId,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.calendar_month_rounded),
                    labelText: 'Calendar',
                    border: InputBorder.none,
                    filled: false,
                  ),
                  items: calendars.map((c) {
                    return DropdownMenuItem(
                      value: c.id,
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: c.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const Gap(8),
                          Text(c.name),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (v) => setState(() => _calendarId = v!),
                ),
              ],
            ),

          const Gap(12),

          // ─── Description ──────────────────────────────────────────────────
          TextField(
            controller: _descController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Description (optional)',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),

          const Gap(12),

          // ─── Location ────────────────────────────────────────────────────
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(
              hintText: 'Location (optional)',
              prefixIcon: Icon(Icons.location_on_rounded),
            ),
          ),

          const Gap(32),
        ],
      ),
    );
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final initial = isStart ? _startTime : _endTime;

    if (_isAllDay) {
      final date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (date == null) return;
      setState(() {
        if (isStart) {
          _startTime = date;
          if (_endTime.isBefore(_startTime)) _endTime = _startTime;
        } else {
          _endTime = date;
        }
      });
    } else {
      final date = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (date == null) return;

      if (!mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(initial),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: child!,
        ),
      );
      if (time == null) return;

      final dt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      setState(() {
        if (isStart) {
          _startTime = dt;
          if (_endTime.isBefore(_startTime)) {
            _endTime = _startTime.add(const Duration(hours: 1));
          }
        } else {
          _endTime = dt;
        }
      });
    }
  }

  void _showRepeatPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            RepeatPickerWidget(
              initialRule: _repeatRule,
              onChanged: (rule) => setState(() => _repeatRule = rule),
            ),
            const Gap(24),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addReminder() async {
    final mins = await _showReminderPicker(10);
    if (mins != null) setState(() => _reminderMinutes.add(mins));
  }

  Future<void> _changeReminder(int idx) async {
    final mins = await _showReminderPicker(_reminderMinutes[idx]);
    if (mins != null) setState(() => _reminderMinutes[idx] = mins);
  }

  Future<int?> _showReminderPicker(int current) {
    final options = [0, 5, 10, 15, 30, 60, 120, 1440];
    return showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Reminder'),
        children: options
            .map((m) => SimpleDialogOption(
                  onPressed: () => Navigator.of(ctx).pop(m),
                  child: Text(_formatReminder(m)),
                ))
            .toList(),
      ),
    );
  }

  String _formatReminder(int minutes) {
    if (minutes == 0) return 'At time of event';
    if (minutes < 60) return '$minutes minutes before';
    if (minutes == 60) return '1 hour before';
    if (minutes < 1440) return '${minutes ~/ 60} hours before';
    return '${minutes ~/ 1440} day(s) before';
  }

  String _formatDateTime(DateTime dt) {
    if (_isAllDay) return DateFormat('EEE, MMM d, y').format(dt);
    return DateFormat('EEE, MMM d, y  h:mm a').format(dt);
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final List<Widget> children;
  const _SectionCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }
}
