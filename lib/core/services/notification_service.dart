import 'notification_payload.dart';

export 'notification_payload.dart';
export 'reminder_plan.dart';

import 'package:flutter_application/features/calendar/domain/event.dart';
import 'package:flutter_application/features/calendar/domain/habit.dart';
import 'package:flutter_application/features/todo/domain/task.dart';

/// Data for the persistent lock screen notification.
class LockScreenContent {
  const LockScreenContent({
    required this.events,
    required this.tasks,
    required this.day,
    this.hideDetails = false,
  });

  final List<CalendarEvent> events;

  /// AC-38: show only how many events and to-dos there are.
  final bool hideDetails;

  /// Incomplete tasks, most relevant first.
  final List<Task> tasks;
  final DateTime day;
}

/// Reminders and the lock screen notification. The Android implementation is
/// `LocalNotificationService` handles platform delivery.
abstract class NotificationService {
  /// Prepares the plugin. [onOpen] runs when the user taps a notification
  /// while the app is alive; [onDataChanged] when a notification action
  /// (Done, Add task) changed the database behind the UI's back.
  Future<void> init({
    void Function(NotificationTarget target)? onOpen,
    void Function()? onDataChanged,
  });

  /// The notification that launched the app, if any.
  Future<NotificationTarget?> launchTarget();

  Future<bool> hasPermission();

  /// Shows the system permission prompt (Android 13+).
  Future<bool> requestPermission();

  /// Replaces every scheduled reminder with the ones due after [now].
  ///
  /// When [habits] is provided, habit reminders are also scheduled (FR-18).
  Future<void> syncReminders({
    required List<Task> tasks,
    required List<CalendarEvent> events,
    required DateTime now,
    List<Habit> habits,
  });

  Future<void> cancelReminders();

  // ── Individual scheduling (FR-18) ──────────────────────────────────────────

  /// Schedules a reminder for [event] based on its [CalendarEvent.reminderMinutes].
  /// Returns the scheduled time, or null when there is no future reminder.
  Future<DateTime?> scheduleForEvent(CalendarEvent event);

  /// Schedules a reminder for [task] based on its [Task.reminderMinutes].
  /// Returns the scheduled time, or null when there is no future reminder.
  Future<DateTime?> scheduleForTask(Task task);

  /// Schedules a reminder for [habit] based on its [Habit.reminderMinutes]
  /// and [Habit.time].  Returns the scheduled time, or null when there is no
  /// future reminder (FR-18).
  Future<DateTime?> scheduleForHabit(Habit habit);

  /// Cancels a scheduled reminder for the given [sourceType] and [sourceId].
  Future<void> cancel(String sourceType, String sourceId);

  // ── Immediate reminders (test / snooze) ────────────────────────────────────

  /// Fires a task reminder right away (Settings → Notifications → test).
  Future<void> showTaskReminder(Task task);

  /// Shows the reminder for [task] again after [delay].
  Future<void> snoozeTask(Task task, Duration delay);

  /// Shows the reminder for [event] again after [delay].
  Future<void> snoozeEvent(
    CalendarEvent event,
    Duration delay, {
    int? reminderLead,
  });

  Future<void> snoozeHabit(
    Habit habit,
    Duration delay, {
    DateTime? occurrenceDay,
  });

  // ── Lock screen ────────────────────────────────────────────────────────────

  Future<void> showLockScreen(LockScreenContent content);

  Future<void> hideLockScreen();

  // ── Quick Note notification (FR-20) ────────────────────────────────────────

  /// Shows or updates the ongoing Quick Note notification with [text] as the
  /// current content (FR-20.01, FR-20.02).
  ///
  /// The notification includes a RemoteInput text field and Save / Open app
  /// action buttons (FR-20.02, FR-20.03).
  Future<void> showQuickNoteNotification(String text);

  /// Hides the Quick Note notification (when the user disables the setting).
  Future<void> hideQuickNoteNotification();
}

/// Disables delivery on web and in the wallpaper renderer. The renderer
/// leaves notification settings alone by keeping the default permission.
class NoopNotificationService implements NotificationService {
  const NoopNotificationService({this.permissionGranted = true});

  final bool permissionGranted;

  @override
  Future<void> init({
    void Function(NotificationTarget target)? onOpen,
    void Function()? onDataChanged,
  }) async {}

  @override
  Future<NotificationTarget?> launchTarget() async => null;

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> syncReminders({
    required List<Task> tasks,
    required List<CalendarEvent> events,
    required DateTime now,
    List<Habit> habits = const [],
  }) async {}

  @override
  Future<void> cancelReminders() async {}

  @override
  Future<DateTime?> scheduleForEvent(CalendarEvent event) async => null;

  @override
  Future<DateTime?> scheduleForTask(Task task) async => null;

  @override
  Future<DateTime?> scheduleForHabit(Habit habit) async => null;

  @override
  Future<void> cancel(String sourceType, String sourceId) async {}

  @override
  Future<void> showTaskReminder(Task task) async {}

  @override
  Future<void> snoozeTask(Task task, Duration delay) async {}

  @override
  Future<void> snoozeEvent(
    CalendarEvent event,
    Duration delay, {
    int? reminderLead,
  }) async {}

  @override
  Future<void> snoozeHabit(
    Habit habit,
    Duration delay, {
    DateTime? occurrenceDay,
  }) async {}

  @override
  Future<void> showLockScreen(LockScreenContent content) async {}

  @override
  Future<void> hideLockScreen() async {}

  @override
  Future<void> showQuickNoteNotification(String text) async {}

  @override
  Future<void> hideQuickNoteNotification() async {}
}
