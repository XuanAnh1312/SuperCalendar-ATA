import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:flutter_application/app/theme/app_colors.dart';
import 'package:flutter_application/app/theme/app_text.dart';
import 'package:flutter_application/core/data/repository.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/core/services/auto_wallpaper_service.dart';
import 'package:flutter_application/core/utils/date_formatter.dart';
import 'package:flutter_application/core/widgets/app_widgets.dart';
import 'package:flutter_application/features/calendar/data/event_repository.dart';
import 'package:flutter_application/features/calendar/domain/event.dart';
import 'package:flutter_application/core/utils/strings.dart';

/// Creates an event, or edits [event] when one is given.
/// Asks which repeats of a recurring event an edit or delete applies to
/// (BR-10). Null when dismissed. Delete stays locked until a scope is chosen.
Future<DeleteScope?> pickEventScope(
  BuildContext context, {
  required String title,
  String? message,
  bool destructive = false,
}) {
  return showModalBottomSheet<DeleteScope>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _EventScopeSheet(
      title: title,
      message: message,
      destructive: destructive,
    ),
  );
}

class _EventScopeSheet extends StatefulWidget {
  const _EventScopeSheet({
    required this.title,
    this.message,
    required this.destructive,
  });

  final String title;
  final String? message;
  final bool destructive;

  @override
  State<_EventScopeSheet> createState() => _EventScopeSheetState();
}

class _EventScopeSheetState extends State<_EventScopeSheet> {
  DeleteScope? _scope;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(widget.title), style: AppText.cardTitle()),
            if (widget.message != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.message!,
                style: AppText.s(12, color: AppColors.muted, height: 1.4),
              ),
            ],
            const SizedBox(height: 8),
            _scopeRow(DeleteScope.one, 'This occurrence', 'Only this event'),
            _scopeRow(
              DeleteScope.fromThis,
              'This and following events',
              'This occurrence and every one after it',
            ),
            _scopeRow(DeleteScope.all, 'Entire series', 'All events'),
            const SizedBox(height: 14),
            Opacity(
              opacity: _scope == null ? 0.4 : 1,
              child: IgnorePointer(
                ignoring: _scope == null,
                child: PrimaryButton(
                  label: widget.destructive ? 'Delete' : 'Save changes',
                  danger: widget.destructive,
                  onTap: () => Navigator.pop(context, _scope),
                ),
              ),
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Cancel',
              soft: true,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scopeRow(DeleteScope scope, String title, String subtitle) {
    final selected = _scope == scope;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _scope = scope),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.border,
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: AppColors.lavender,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(title),
                    style: AppText.s(14, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr(subtitle),
                    style: AppText.s(11, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EventFormScreen extends StatefulWidget {
  const EventFormScreen({
    super.key,
    this.initialDate,
    this.initialTitle,
    this.initialStartMinutes,
    this.initialEndMinutes,
    this.event,
  });

  /// Day preselected for a new event.
  final DateTime? initialDate;
  final String? initialTitle;
  final int? initialStartMinutes;
  final int? initialEndMinutes;

  /// Event being edited; null to create one.
  final CalendarEvent? event;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  late final _title = TextEditingController(
    text: widget.event?.title ?? widget.initialTitle,
  );
  late final _location = TextEditingController(text: widget.event?.location);
  late final _notes = TextEditingController(text: widget.event?.description);

  DateTime? _date;
  late int _start =
      widget.event?.startMinutes ?? widget.initialStartMinutes ?? 14 * 60;
  late int _end = widget.event == null
      ? widget.initialEndMinutes ?? 15 * 60
      : widget.event!.endTime.hour * 60 + widget.event!.endTime.minute;
  int _endDayOffset = 0;
  late int _color = widget.event?.colorIndex ?? 0;
  late String _category = widget.event?.category ?? 'Work';
  int? _reminder;
  List<int>? _reminderOffsets;
  late String _repeat = widget.event?.repeatLabel ?? 'Never';
  String? _calendar;
  late final List<String> _guests = [...?widget.event?.guests];
  bool _initialized = false;

  bool get _editing => widget.event != null;
  bool get _prefilled => !_editing && widget.initialTitle != null;
  String get _submitLabel => _editing
      ? 'Save changes'
      : _prefilled
      ? 'Add to calendar'
      : 'Create event';

  String? _repeatRule(String repeat) => switch (repeat) {
    'Every day' => 'FREQ=DAILY',
    'Weekdays' => 'FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR',
    'Every week' => 'FREQ=WEEKLY',
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final app = AppScope.read(context);
    final event = widget.event;
    _date = event?.date ?? widget.initialDate ?? app.today;
    if (event != null) {
      _endDayOffset =
          DateTime.utc(
                event.endTime.year,
                event.endTime.month,
                event.endTime.day,
              )
              .difference(
                DateTime.utc(event.date.year, event.date.month, event.date.day),
              )
              .inDays;
    }
    _reminder = event == null
        ? app.settings.defaultReminderMinutes
        : event.reminderMinutes;
    _calendar = event?.calendar ?? app.settings.defaultCalendar;
    if (event == null && widget.initialEndMinutes == null) {
      _end = (_start + app.settings.defaultEventDurationMinutes).clamp(
        _start + 5,
        24 * 60 - 1,
      );
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final start = await showTimePicker(
      context: context,
      helpText: tr('Start time'),
      initialTime: TimeOfDay(hour: _start ~/ 60, minute: _start % 60),
    );
    if (start == null || !mounted) return;
    final duration = (_end + _endDayOffset * 1440 - _start).clamp(5, 1440);
    final newStart = start.hour * 60 + start.minute;
    final suggestedEnd = (newStart + duration) % 1440;
    final end = await showTimePicker(
      context: context,
      helpText: tr('End time'),
      initialTime: TimeOfDay(
        hour: suggestedEnd ~/ 60,
        minute: suggestedEnd % 60,
      ),
    );
    if (!mounted) return;
    setState(() {
      _start = newStart;
      final picked = end == null ? suggestedEnd : end.hour * 60 + end.minute;
      // An end before the start is kept so the form can flag it (AC-14).
      _end = picked;
    });
  }

  Future<void> _choose(
    String title,
    List<String> options,
    String current,
    ValueChanged<String> onPicked,
  ) async {
    final picked = await pickOption(
      context,
      title: title,
      options: options,
      current: current,
    );
    if (picked != null) setState(() => onPicked(picked));
  }

  Future<void> _chooseReminder() async {
    final selected = {
      ...?(_reminderOffsets ?? widget.event?.reminderLeadTimes),
      if (_reminderOffsets == null && widget.event == null && _reminder != null)
        _reminder!,
    };
    final result = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(tr('Reminders')),
                ),
                for (final minutes in ({
                  0,
                  5,
                  10,
                  15,
                  30,
                  60,
                  120,
                  1440,
                  ...selected,
                }.toList()..sort()))
                  CheckboxListTile(
                    title: Text(formatReminder(minutes)),
                    value: selected.contains(minutes),
                    onChanged: (checked) => update(() {
                      checked == true
                          ? selected.add(minutes)
                          : selected.remove(minutes);
                    }),
                  ),
                TextButton(
                  onPressed: () => update(selected.clear),
                  child: Text(tr('None')),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(context, selected.toList()..sort()),
                  child: Text(tr('Done')),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
    if (result != null)
      setState(() {
        _reminderOffsets = result;
        _reminder = result.firstOrNull;
      });
  }

  Future<void> _addGuest() async {
    final name = await promptText(
      context,
      title: 'Add guest',
      hint: 'Guest name',
    );
    if (name == null || name.isEmpty) return;
    final parts = name.split(RegExp(r'\s+'));
    final initials = parts.length > 1
        ? '${parts.first[0]}${parts.last[0]}'
        : name.substring(0, name.length >= 2 ? 2 : 1);
    setState(() => _guests.add(initials.toUpperCase()));
  }

  /// The rule to save; an unchanged choice keeps the stored rule (and any
  /// UNTIL it carries).
  String? get _rule => _repeat == widget.event?.repeatLabel
      ? widget.event!.repeatRule
      : _repeatRule(_repeat);

  /// AC-14: an event must end after it starts.
  bool get _timeValid => _endDayOffset > 0 || _end > _start;

  Future<void> _pickEndDate() async {
    final date = _date!;
    final endDate = DateTime(date.year, date.month, date.day + _endDayOffset);
    final picked = await showDatePicker(
      context: context,
      initialDate: endDate,
      firstDate: date,
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _endDayOffset = DateTime.utc(
        picked.year,
        picked.month,
        picked.day,
      ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
    });
  }

  Future<void> _save() async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      showAppSnack(context, 'Give the event a title first');
      return;
    }
    if (!_timeValid) {
      setState(() {});
      return;
    }
    final app = AppScope.read(context);
    final date = _date!;
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      _start ~/ 60,
      _start % 60,
    );
    final end = DateTime(
      date.year,
      date.month,
      date.day + _endDayOffset,
      _end ~/ 60,
      _end % 60,
    );
    final existing = widget.event;
    CalendarEvent build(String id) => CalendarEvent(
      id: id,
      title: title,
      description: _notes.text.trim(),
      startTime: start,
      endTime: end,
      location: _location.text.trim(),
      reminderMinutes: _reminder,
      reminderOffsets: _reminderOffsets ?? widget.event?.reminderOffsets,
      colorIndex: _color,
      category: _category,
      repeatRule: _rule,
      calendar: _calendar!,
      guests: [..._guests],
    );
    // [existing] may be one repeat of a series (BR-10).
    final series = existing == null ? null : app.events.byId(existing.id);
    if (series != null && series.isRecurring) {
      final scope = await pickEventScope(context, title: 'Save changes to');
      if (scope == null || !mounted) return;
      final occurrence = existing!.originalOccurrenceDate ?? existing.date;
      switch (scope) {
        case DeleteScope.one:
          // The edited repeat becomes a standalone event.
          app.events.deleteScope(series, scope, occurrenceDate: occurrence);
          app.events.add(build(newId('event'))..repeatRule = null);
        case DeleteScope.fromThis:
          // End the old series here and start a new one with the edits.
          app.events.deleteScope(series, scope, occurrenceDate: occurrence);
          app.events.add(build(newId('event')));
        case DeleteScope.all:
          final edited = build(series.id);
          // Keep the series' first day; only the time of day changes.
          final shift = DateTime(
            series.date.year,
            series.date.month,
            series.date.day,
          ).difference(DateTime(date.year, date.month, date.day));
          series
            ..title = edited.title
            ..description = edited.description
            ..startTime = edited.startTime.add(shift)
            ..endTime = edited.endTime.add(shift)
            ..location = edited.location
            ..reminderMinutes = edited.reminderMinutes
            ..reminderOffsets = edited.reminderOffsets
            ..colorIndex = edited.colorIndex
            ..category = edited.category
            ..repeatRule = edited.repeatRule
            ..calendar = edited.calendar
            ..guests = edited.guests;
          app.events.save(series);
      }
    } else if (existing == null) {
      app.events.add(
        CalendarEvent(
          id: newId('event'),
          title: title,
          description: _notes.text.trim(),
          startTime: start,
          endTime: end,
          location: _location.text.trim(),
          reminderMinutes: _reminder,
          reminderOffsets: _reminderOffsets ?? widget.event?.reminderOffsets,
          colorIndex: _color,
          category: _category,
          repeatRule: _rule,
          calendar: _calendar!,
          guests: _guests,
        ),
      );
    } else {
      existing
        ..title = title
        ..description = _notes.text.trim()
        ..startTime = start
        ..endTime = end
        ..location = _location.text.trim()
        ..reminderMinutes = _reminder
        ..reminderOffsets = _reminderOffsets ?? existing.reminderOffsets
        ..colorIndex = _color
        ..category = _category
        ..repeatRule = _rule
        ..calendar = _calendar!
        ..guests = [..._guests];
      app.events.save(existing);
    }
    app.selectDay(date);
    if (_prefilled && supportsDailyWallpaper) {
      unawaited(_refreshWallpaperAfterSave(app));
    }
    if (_reminder != null) unawaited(app.ensureRemindersCanFire());
    Navigator.of(context).pop();
    showAppSnack(
      context,
      existing == null
          ? trf('Event "{title}" created', {'title': title})
          : 'Event updated',
    );
  }

  Future<void> _refreshWallpaperAfterSave(AppState app) async {
    try {
      await app.events.flush();
      await AutoWallpaperService.catchUp(
        contentRevision: AutoWallpaperService.contentRevision(app),
      );
    } catch (error) {
      debugPrint('Could not save event for the wallpaper update: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
        titleSpacing: 18,
        title: TopBar(
          title: _editing ? 'Edit event' : 'New event',
          close: true,
          trailing: _prefilled
              ? TopBarAction(label: _submitLabel, onTap: _save)
              : null,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          children: [
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              borderColor: AppColors.primary,
              borderWidth: 1.5,
              shadow: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('EVENT TITLE'),
                    style: AppText.s(10, color: AppColors.primary),
                  ),
                  TextField(
                    controller: _title,
                    autofocus: !_editing && !_prefilled,
                    style: AppText.s(18),
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      hintText: tr('Add title'),
                      hintStyle: AppText.s(18, color: AppColors.faint),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FieldTile(
                    icon: LucideIcons.calendar,
                    label: 'Date',
                    value: dayMonth(_date!),
                    onTap: _pickDate,
                  ),
                ),
                Expanded(
                  child: FieldTile(
                    icon: LucideIcons.clock3,
                    label: 'Time',
                    value: '${formatMinutes(_start)}–${formatMinutes(_end)}',
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            FieldTile(
              icon: LucideIcons.calendar,
              label: 'End date',
              value: dayMonth(
                DateTime(_date!.year, _date!.month, _date!.day + _endDayOffset),
              ),
              onTap: _pickEndDate,
            ),
            if (!_timeValid)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Text(
                  tr('End time must be after the start time'),
                  style: AppText.s(11, color: AppColors.danger),
                ),
              ),
            Row(
              children: [
                AppCard(
                  shadow: false,
                  borderColor: Colors.transparent,
                  padding: const EdgeInsets.fromLTRB(13, 11, 16, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('COLOR'), style: AppText.label()),
                      const SizedBox(height: 7),
                      ColorDots(
                        colors: AppColors.accents,
                        index: _color,
                        onChanged: (i) => setState(() => _color = i),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FieldTile(
                    icon: LucideIcons.briefcaseBusiness,
                    label: 'Category',
                    value: _category,
                    onTap: () => _choose(
                      'Category',
                      const ['Work', 'Personal', 'Health', 'Finance'],
                      _category,
                      (v) => _category = v,
                    ),
                  ),
                ),
              ],
            ),
            InlineField(
              icon: LucideIcons.mapPin,
              label: 'Location',
              controller: _location,
              hint: 'Add location',
            ),
            Row(
              children: [
                Expanded(
                  child: FieldTile(
                    icon: LucideIcons.bell,
                    label: 'Reminder',
                    value:
                        (_reminderOffsets ??
                                widget.event?.reminderLeadTimes ??
                                [if (_reminder != null) _reminder!])
                            .isEmpty
                        ? formatReminder(null)
                        : (_reminderOffsets ??
                                  widget.event?.reminderLeadTimes ??
                                  [_reminder!])
                              .map(formatReminder)
                              .join(', '),
                    onTap: _chooseReminder,
                  ),
                ),
                Expanded(
                  child: FieldTile(
                    icon: LucideIcons.repeat2,
                    label: 'Repeat',
                    value: _repeat,
                    onTap: () => _choose(
                      'Repeat',
                      const ['Never', 'Every day', 'Weekdays', 'Every week'],
                      _repeat,
                      (v) => _repeat = v,
                    ),
                  ),
                ),
              ],
            ),
            InlineField(
              icon: LucideIcons.notebookPen,
              label: 'Notes',
              controller: _notes,
              hint: 'Add a description',
              multiline: true,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < _guests.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onLongPress: () => setState(() => _guests.removeAt(i)),
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: i.isEven
                            ? AppColors.pink
                            : AppColors.blue,
                        child: Text(
                          _guests[i],
                          style: AppText.s(9.5, weight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    _guests.isEmpty
                        ? tr('No guests')
                        : trf(
                            _guests.length == 1 ? '{n} guest' : '{n} guests',
                            {'n': _guests.length},
                          ),
                    style: AppText.s(11, color: AppColors.muted),
                  ),
                ),
                SoftPill(
                  label: 'Add guests',
                  icon: LucideIcons.userPlus,
                  onTap: _addGuest,
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppCard(
              shadow: false,
              borderColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              onTap: () => _choose(
                'Calendar',
                const ['Personal', 'Work', 'Family'],
                _calendar!,
                (v) => _calendar = v,
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.accent(_color),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '${app.user.firstName} · $_calendar',
                      style: AppText.s(12),
                    ),
                  ),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 14,
                    color: AppColors.faint,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: _submitLabel,
              icon: _editing ? LucideIcons.check : LucideIcons.calendarPlus,
              onTap: _save,
            ),
          ],
        ),
      ),
    );
  }
}
