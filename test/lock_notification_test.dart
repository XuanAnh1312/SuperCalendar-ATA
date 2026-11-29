// Tests for the lock screen notification checkbox feature (FR-19) and related
// notification-action logic owned by Person 2 (Thiên Ân).
//
// All tests use MemoryDocumentStore and NoopNotificationService so they run
// without a real database, emulator or notification permission.

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application/core/data/document_store.dart';
import 'package:flutter_application/core/services/notification_actions.dart';
import 'package:flutter_application/core/services/notification_service.dart';
import 'package:flutter_application/core/utils/date_formatter.dart';
import 'package:flutter_application/features/todo/data/task_repository.dart';
import 'package:flutter_application/features/todo/domain/task.dart';

// ---------------------------------------------------------------------------
// Minimal in-memory DocumentStore for unit tests (no SQLite).
// ---------------------------------------------------------------------------
class _MemoryStore implements DocumentStore {
  final _data = <String, Map<String, Map<String, dynamic>>>{};

  @override
  Future<List<Map<String, dynamic>>> readAll(String collection) async =>
      (_data[collection] ?? {}).values.toList();

  @override
  Future<void> put(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) async {
    (_data[collection] ??= {})[id] = Map.from(data);
  }

  @override
  Future<void> delete(String collection, String id) async =>
      _data[collection]?.remove(id);

  @override
  Future<void> close() async {}
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a fresh [TaskRepository] backed by [store], optionally with a
/// fixed [clock].
Future<TaskRepository> _makeRepo(
  DocumentStore store, {
  DateTime Function()? clock,
}) async {
  final repo = TaskRepository(store, clock: clock);
  await repo.load();
  return repo;
}

Task _task({
  String id = 'task-1',
  String title = 'Buy milk',
  bool completed = false,
  DateTime? dueDate,
  DateTime? updatedAt,
  String repeat = 'Never',
}) => Task(
  id: id,
  title: title,
  completed: completed,
  dueDate: dueDate,
  updatedAt: updatedAt,
  createdAt: DateTime(2026, 11, 29),
  repeat: repeat,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  final today = DateTime(2026, 11, 29);

  // ---- lockScreenTasks -------------------------------------------------------

  group('TaskRepository.lockScreenTasks', () {
    test('FR-19: incomplete tasks appear in the list', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      final t1 = _task(id: 'a', title: 'Task A', dueDate: today);
      final t2 = _task(id: 'b', title: 'Task B');
      repo.insert(t1);
      repo.insert(t2);

      final result = repo.lockScreenTasks(today);
      expect(result.map((t) => t.id), containsAll(['a', 'b']));
    });

    test('FR-19: task completed TODAY is included', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      final task = _task(
        id: 'done-today',
        completed: true,
        updatedAt: today.add(const Duration(hours: 2)),
      );
      repo.insert(task);

      final result = repo.lockScreenTasks(today);
      expect(result.any((t) => t.id == 'done-today'), isTrue);
    });

    test('FR-19: task completed YESTERDAY is excluded', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      final yesterday = today.subtract(const Duration(days: 1));
      final task = _task(
        id: 'done-yesterday',
        completed: true,
        updatedAt: yesterday,
      );
      repo.insert(task);

      final result = repo.lockScreenTasks(today);
      expect(result.any((t) => t.id == 'done-yesterday'), isFalse);
    });

    test(
      'FR-19: today-due incomplete tasks come before undated ones',
      () async {
        final store = _MemoryStore();
        final repo = await _makeRepo(store, clock: () => today);

        final undated = _task(id: 'undated', title: 'Undated');
        final dueToday = _task(id: 'due', title: 'Due Today', dueDate: today);
        repo.insert(undated);
        repo.insert(dueToday);

        final result = repo.lockScreenTasks(today);
        final ids = result.map((t) => t.id).toList();
        expect(ids.indexOf('due'), lessThan(ids.indexOf('undated')));
      },
    );

    test('FR-19: a ticked task keeps its row among 8 open tasks', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);
      for (var i = 0; i < 8; i++) {
        repo.insert(_task(id: 'task-$i', title: 'Task $i', dueDate: today));
      }
      final before = repo.lockScreenTasks(today).map((t) => t.id).toList();

      repo.toggle(repo.byId('task-1')!);

      final after = repo.lockScreenTasks(today);
      expect(after.map((t) => t.id).toList(), before);
      expect(after[1].completed, isTrue);
    });

    test('FR-19: respects the limit parameter', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      for (var i = 0; i < 10; i++) {
        repo.insert(_task(id: 'task-$i', title: 'Task $i'));
      }

      expect(repo.lockScreenTasks(today, limit: 3).length, 3);
      expect(repo.lockScreenTasks(today, limit: 5).length, 5);
    });
  });

  // ---- toggle via handleNotificationAction ----------------------------------

  group('handleNotificationAction toggle_task', () {
    test('FR-19: toggle_task completes an incomplete task', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      final task = _task(id: 'task-toggle', title: 'Toggle me');
      repo.insert(task);
      await repo.flush();

      final changed = await handleNotificationAction(
        store: store,
        notifications: const NoopNotificationService(),
        actionId: 'toggle_task',
        payload: '{"type":"lock","id":"task-toggle"}',
        clock: () => today,
      );

      expect(changed, isTrue);

      // Reload to verify persisted state.
      final repo2 = await _makeRepo(store, clock: () => today);
      final toggled = repo2.byId('task-toggle');
      expect(toggled?.completed, isTrue);
    });

    test('FR-19: toggle_task un-completes a completed task', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      // Insert as completed.
      final task = _task(
        id: 'task-untoggle',
        completed: true,
        updatedAt: today,
      );
      repo.insert(task);
      await repo.flush();

      final changed = await handleNotificationAction(
        store: store,
        notifications: const NoopNotificationService(),
        actionId: 'toggle_task',
        payload: '{"type":"lock","id":"task-untoggle"}',
        clock: () => today,
      );

      expect(changed, isTrue);

      final repo2 = await _makeRepo(store, clock: () => today);
      expect(repo2.byId('task-untoggle')?.completed, isFalse);
    });

    test(
      'FR-19: toggle_task on a recurring task creates next occurrence',
      () async {
        final store = _MemoryStore();
        final repo = await _makeRepo(store, clock: () => today);

        final task = _task(
          id: 'task-recurring',
          title: 'Daily standup',
          dueDate: today,
          repeat: 'Daily',
        );
        repo.insert(task);
        await repo.flush();

        await handleNotificationAction(
          store: store,
          notifications: const NoopNotificationService(),
          actionId: 'toggle_task',
          payload: '{"type":"lock","id":"task-recurring"}',
          clock: () => today,
        );

        final repo2 = await _makeRepo(store, clock: () => today);
        final tomorrow = dateOnly(today.add(const Duration(days: 1)));
        final nextOccurrence = repo2.items
            .where((t) => t.title == 'Daily standup' && !t.completed)
            .toList();
        expect(nextOccurrence, isNotEmpty);
        expect(dateOnly(nextOccurrence.first.dueDate!), equals(tomorrow));
      },
    );

    test(
      'FR-19: tick then untick a recurring task leaves no duplicate',
      () async {
        final store = _MemoryStore();
        final repo = await _makeRepo(store, clock: () => today);
        repo.insert(
          _task(
            id: 'task-recurring',
            title: 'Daily standup',
            dueDate: today,
            repeat: 'Daily',
          ),
        );
        await repo.flush();
        for (var i = 0; i < 2; i++) {
          await handleNotificationAction(
            store: store,
            notifications: const NoopNotificationService(),
            actionId: 'toggle_task',
            payload: '{"type":"lock","id":"task-recurring"}',
            clock: () => today,
          );
        }

        final repo2 = await _makeRepo(store, clock: () => today);
        final copies = repo2.items.where((t) => t.title == 'Daily standup');
        expect(copies.length, 1);
        expect(copies.single.completed, isFalse);
      },
    );

    test('FR-19: toggle_task returns false when task id not found', () async {
      final store = _MemoryStore();

      final changed = await handleNotificationAction(
        store: store,
        notifications: const NoopNotificationService(),
        actionId: 'toggle_task',
        payload: '{"type":"lock","id":"nonexistent"}',
        clock: () => today,
      );

      expect(changed, isFalse);
    });
  });

  // ---- LockScreenContent tasks list filtering --------------------------------

  group('LockScreenContent tasks filtering', () {
    test(
      'AC-38: completed-today tasks included in lockScreenTasks for Kotlin',
      () async {
        final store = _MemoryStore();
        final repo = await _makeRepo(store, clock: () => today);

        final open = _task(id: 'open', dueDate: today);
        final doneToday = _task(
          id: 'done-today',
          completed: true,
          updatedAt: today.add(const Duration(hours: 3)),
        );
        repo.insert(open);
        repo.insert(doneToday);

        final tasks = repo.lockScreenTasks(today);
        // LockScreenContent carries both; Kotlin draws ☑ with strikethrough.
        expect(tasks.any((t) => t.id == 'done-today'), isTrue);
      },
    );

    test('AC-38: summary to-do count uses only incomplete tasks', () async {
      final store = _MemoryStore();
      final repo = await _makeRepo(store, clock: () => today);

      repo.insert(_task(id: 'open1', dueDate: today));
      repo.insert(
        _task(
          id: 'done1',
          completed: true,
          updatedAt: today.add(const Duration(hours: 1)),
        ),
      );

      final allTasks = repo.lockScreenTasks(today);
      final pendingCount = allTasks.where((t) => !t.completed).length;
      // summary should say "1 to-do", not "2 to-dos"
      expect(pendingCount, 1);
    });
  });
}
