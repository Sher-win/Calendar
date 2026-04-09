import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import '../models/repeat_rule.dart';
import '../theme/app_theme.dart';

/// A visual, tap-friendly repeat rule builder.
/// No confusing dropdowns — everything is a tappable chip or toggle.
class RepeatPickerWidget extends StatefulWidget {
  final RepeatRule initialRule;
  final ValueChanged<RepeatRule> onChanged;

  const RepeatPickerWidget({
    super.key,
    required this.initialRule,
    required this.onChanged,
  });

  @override
  State<RepeatPickerWidget> createState() => _RepeatPickerWidgetState();
}

class _RepeatPickerWidgetState extends State<RepeatPickerWidget> {
  late RepeatRule _rule;

  @override
  void initState() {
    super.initState();
    _rule = widget.initialRule;
  }

  void _update(RepeatRule newRule) {
    setState(() => _rule = newRule);
    widget.onChanged(newRule);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── Frequency chips ─────────────────────────────────────────────
        Text('Repeat', style: theme.textTheme.labelLarge),
        const Gap(8),
        _FrequencySelector(
          selected: _rule.frequency,
          onSelected: (freq) {
            _update(_rule.copyWith(
              frequency: freq,
              weekDays: freq == RepeatFrequency.weekly
                  ? {}
                  : _rule.weekDays,
            ));
          },
        ),

        if (_rule.frequency != RepeatFrequency.none) ...[
          const Gap(16),

          // ─── Interval ────────────────────────────────────────────────────
          _IntervalPicker(
            frequency: _rule.frequency,
            interval: _rule.interval,
            onChanged: (v) => _update(_rule.copyWith(interval: v)),
          ),

          // ─── Week day selector ───────────────────────────────────────────
          if (_rule.frequency == RepeatFrequency.weekly) ...[
            const Gap(16),
            Text('On days', style: theme.textTheme.labelLarge),
            const Gap(8),
            _WeekDaySelector(
              selected: _rule.weekDays,
              onChanged: (days) => _update(_rule.copyWith(weekDays: days)),
            ),
          ],

          const Gap(16),

          // ─── End condition ───────────────────────────────────────────────
          Text('Ends', style: theme.textTheme.labelLarge),
          const Gap(8),
          _EndConditionPicker(
            rule: _rule,
            onChanged: _update,
          ),
        ],
      ],
    );
  }
}

// ─── Frequency chip selector ─────────────────────────────────────────────────

class _FrequencySelector extends StatelessWidget {
  final RepeatFrequency selected;
  final ValueChanged<RepeatFrequency> onSelected;

  const _FrequencySelector(
      {required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final options = [
      (RepeatFrequency.none, 'Never'),
      (RepeatFrequency.daily, 'Daily'),
      (RepeatFrequency.weekly, 'Weekly'),
      (RepeatFrequency.monthly, 'Monthly'),
      (RepeatFrequency.yearly, 'Yearly'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((o) {
        final isSelected = o.$1 == selected;
        return FilterChip(
          label: Text(o.$2),
          selected: isSelected,
          onSelected: (_) => onSelected(o.$1),
          showCheckmark: false,
        );
      }).toList(),
    );
  }
}

// ─── Interval picker ─────────────────────────────────────────────────────────

class _IntervalPicker extends StatelessWidget {
  final RepeatFrequency frequency;
  final int interval;
  final ValueChanged<int> onChanged;

  const _IntervalPicker({
    required this.frequency,
    required this.interval,
    required this.onChanged,
  });

  String get _unit {
    switch (frequency) {
      case RepeatFrequency.daily:
        return interval == 1 ? 'day' : 'days';
      case RepeatFrequency.weekly:
        return interval == 1 ? 'week' : 'weeks';
      case RepeatFrequency.monthly:
        return interval == 1 ? 'month' : 'months';
      case RepeatFrequency.yearly:
        return interval == 1 ? 'year' : 'years';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Text('Every', style: theme.textTheme.labelLarge),
        const Gap(12),
        _CounterButton(
          icon: Icons.remove,
          onPressed: interval > 1 ? () => onChanged(interval - 1) : null,
        ),
        const Gap(8),
        SizedBox(
          width: 40,
          child: Text(
            '$interval',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const Gap(8),
        _CounterButton(
          icon: Icons.add,
          onPressed: interval < 99 ? () => onChanged(interval + 1) : null,
        ),
        const Gap(8),
        Text(_unit, style: theme.textTheme.labelLarge),
      ],
    );
  }
}

class _CounterButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;

  const _CounterButton({required this.icon, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: FilledButton.tonal(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
        ),
        child: Icon(icon, size: 16),
      ),
    );
  }
}

// ─── Week day selector ────────────────────────────────────────────────────────

class _WeekDaySelector extends StatelessWidget {
  final Set<WeekDay> selected;
  final ValueChanged<Set<WeekDay>> onChanged;

  const _WeekDaySelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final days = [
      (WeekDay.mon, 'M'),
      (WeekDay.tue, 'T'),
      (WeekDay.wed, 'W'),
      (WeekDay.thu, 'T'),
      (WeekDay.fri, 'F'),
      (WeekDay.sat, 'S'),
      (WeekDay.sun, 'S'),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: days.map((d) {
        final isSelected = selected.contains(d.$1);
        return GestureDetector(
          onTap: () {
            final newSet = Set<WeekDay>.from(selected);
            if (isSelected) {
              newSet.remove(d.$1);
            } else {
              newSet.add(d.$1);
            }
            onChanged(newSet);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                d.$2,
                style: TextStyle(
                  color: isSelected
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─── End condition picker ─────────────────────────────────────────────────────

class _EndConditionPicker extends StatelessWidget {
  final RepeatRule rule;
  final ValueChanged<RepeatRule> onChanged;

  const _EndConditionPicker({required this.rule, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        // Never
        _RadioTile(
          title: 'Never',
          selected: rule.endType == RepeatEndType.never,
          onTap: () => onChanged(rule.copyWith(endType: RepeatEndType.never)),
        ),

        // After N occurrences
        _RadioTile(
          title: 'After',
          trailing: rule.endType == RepeatEndType.afterCount
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CounterButton(
                      icon: Icons.remove,
                      onPressed: (rule.endAfterCount ?? 1) > 1
                          ? () => onChanged(rule.copyWith(
                              endAfterCount: (rule.endAfterCount ?? 2) - 1))
                          : null,
                    ),
                    const Gap(8),
                    Text(
                      '${rule.endAfterCount ?? 1}',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Gap(8),
                    _CounterButton(
                      icon: Icons.add,
                      onPressed: () => onChanged(rule.copyWith(
                          endAfterCount: (rule.endAfterCount ?? 1) + 1)),
                    ),
                    const Gap(8),
                    Text(
                      'times',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                )
              : null,
          selected: rule.endType == RepeatEndType.afterCount,
          onTap: () => onChanged(rule.copyWith(
              endType: RepeatEndType.afterCount, endAfterCount: 5)),
        ),

        // On specific date
        _RadioTile(
          title: 'On date',
          trailing: rule.endType == RepeatEndType.onDate
              ? TextButton.icon(
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(rule.endDate != null
                      ? '${rule.endDate!.month}/${rule.endDate!.day}/${rule.endDate!.year}'
                      : 'Pick date'),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: rule.endDate ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      onChanged(rule.copyWith(
                          endType: RepeatEndType.onDate, endDate: picked));
                    }
                  },
                )
              : null,
          selected: rule.endType == RepeatEndType.onDate,
          onTap: () => onChanged(rule.copyWith(endType: RepeatEndType.onDate)),
        ),
      ],
    );
  }
}

class _RadioTile extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  const _RadioTile({
    required this.title,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Radio<bool>(
              value: true,
              groupValue: selected,
              onChanged: (_) => onTap(),
              visualDensity: VisualDensity.compact,
            ),
            const Gap(4),
            Text(title, style: theme.textTheme.bodyMedium),
            if (trailing != null) ...[
              const Gap(12),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

