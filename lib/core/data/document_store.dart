/// Names of the collections kept in the local database.
abstract final class Collections {
  static const users = 'users';
  static const settings = 'settings';
  static const events = 'events';
  static const tasks = 'tasks';
  static const notes = 'notes';
  static const habits = 'habits';
  static const habitOccurrences = 'habit_occurrences';
  static const goals = 'goals';
  static const themes = 'themes';
  static const templates = 'templates';
  static const purchases = 'purchases';
  static const layouts = 'layouts';
  static const eventExceptions = 'event_exceptions';

  static const all = [
    users,
    settings,
    events,
    tasks,
    notes,
    habits,
    habitOccurrences,
    goals,
    themes,
    templates,
    purchases,
    layouts,
    eventExceptions,
  ];
}

/// The single local data source. The app, the lock screen and the
/// notification actions all read and write through this interface.
abstract class DocumentStore {
  Future<List<Map<String, dynamic>>> readAll(String collection);

  Future<void> put(String collection, String id, Map<String, dynamic> data);

  Future<void> delete(String collection, String id);

  Future<void> close();
}

/// Consistent reads and an atomic, non-overwriting restore for planner data.
abstract interface class PlannerBackupStore implements DocumentStore {
  Future<Map<String, List<Map<String, dynamic>>>> readPlannerSnapshot(
    List<String> collections,
  );
  Future<int> importMissingDocuments(
    Map<String, List<Map<String, dynamic>>> collections,
  );
}
