import 'package:hive_flutter/hive_flutter.dart';

import '../models/task.dart';
import 'task_forecast.dart';

typedef SavedRoute = ({String from, String to, int minutes});

class TaskRepository {
  late Box _box;
  late Box _settings;

  static const _initialPlaces = ['Дом'];

    Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox('tasks');
    _settings = await Hive.openBox('planner_settings');

    const version = 2;
    final savedVersion = _settings.get('activityClassifierVersion');
    final reclassifyAll = savedVersion != version;
    final history = getAllTasks();

    // При переходе на новый алгоритм начинаем с чистого каталога.
    // Иначе старая метка «Другие дела → Книга» может сама себя закрепить.
    final labeled = <Task>[];

    if (!reclassifyAll) {
      labeled.addAll(
        history.where((task) => task.topic != null && task.kind != null),
      );
    }

    for (final task in history) {
      if (!reclassifyAll && task.topic != null && task.kind != null) {
        continue;
      }

      final activity = TaskForecaster.classify(
        task.title,
        task.comment ?? '',
        labeled,
      );

      if (task.topic != activity.topic || task.kind != activity.kind) {
        task.topic = activity.topic;
        task.kind = activity.kind;
        await updateTask(task);
      }

      labeled.add(task);
    }

    if (reclassifyAll) {
      await _settings.put('activityClassifierVersion', version);
    }
  }

  Box get box => _box;

  Future<void> addTask(Task task) async {
    final result = TaskForecaster.forecast(task, getAllTasks());
    task.topic = result.activity.topic;
    task.kind = result.activity.kind;
    task.predictedMinutes = result.minutes;
    await _box.put(task.id, task.toMap());
  }

  List<Task> getAllTasks() {
    return _box.values.map((row) => Task.fromMap(row)).toList();
  }

  Future<void> updateTask(Task task) async {
    await _box.put(task.id, task.toMap());
  }

    Future<void> editTask(Task edited) async {
    final saved = _box.get(edited.id);
    if (saved == null) {
      throw StateError('Эта задача уже удалена');
    }

    final previous = Task.fromMap(saved);

    final descriptionChanged =
        previous.title != edited.title ||
        (previous.comment ?? '') != (edited.comment ?? '');

    final forecastInputsChanged =
        descriptionChanged || previous.difficulty != edited.difficulty;

    edited.topic = previous.topic;
    edited.kind = previous.kind;
    edited.predictedMinutes = previous.predictedMinutes;

    if (forecastInputsChanged) {
      // Исключаем саму задачу из истории.
      final history = getAllTasks()
          .where((task) => task.id != edited.id)
          .toList();

      if (!previous.isCompleted) {
        final result = TaskForecaster.forecast(edited, history);
        edited.topic = result.activity.topic;
        edited.kind = result.activity.kind;
        edited.predictedMinutes = result.minutes;
      } else if (descriptionChanged) {
        // Для завершённого дела уточняем категорию.
        // Прогноз сохраняем таким, каким он был до выполнения.
        final activity = TaskForecaster.classify(
          edited.title,
          edited.comment ?? '',
          history,
        );
        edited.topic = activity.topic;
        edited.kind = activity.kind;
      }
    }

    await updateTask(edited);
  }

  Future<void> deleteTask(String id) async {
    await _box.delete(id);
  }

  List<Task> getTasksForDay(DateTime date) {
    return getAllTasks().where((task) {
      return task.deadline.year == date.year &&
          task.deadline.month == date.month &&
          task.deadline.day == date.day;
    }).toList();
  }

  Map<String, int> getDayStats(DateTime date) {
    final tasks = getTasksForDay(date);
    return {
      'planned': tasks.length,
      'completed': tasks.where((task) => task.isCompleted).length,
    };
  }

  // Места

    List<String> get places {
    final saved = _settings.get('places');

    if (saved is! List) {
  final result = List<String>.of(_initialPlaces);

  const oldPlaces = ['Дом', 'Зал', 'Институт'];

  for (final place in oldPlaces) {
    if (place == 'Дом') continue;

    final hasRoute = oldPlaces.any(
      (other) =>
          other != place &&
          travelMinutes(place, other) != null,
    );

    if (hasRoute) {
      result.add(place);
    }
  }

  return result;
}

    return <String>{
      'Дом',
      ...saved.whereType<String>(),
    }.toList();
  }

  Future<void> deletePlace(String name) async {
    if (name == 'Дом') {
      throw const FormatException('Дом используется как начало дня');
    }

    final updated = places;
    if (!updated.remove(name)) return;

    await _settings.put('places', updated);
  }

  Future<void> addPlace(String rawName) async {
    final name = rawName.trim().replaceAll(RegExp(r'\s+'), ' ');

    if (name.isEmpty) {
      throw const FormatException('Введи название места');
    }

    final current = places;
    if (current.any((place) => place.toLowerCase() == name.toLowerCase())) {
      throw const FormatException('Такое место уже есть');
    }

    await _settings.put('places', [...current, name]);
  }

  // Маршруты. Одна запись действует в обе стороны.

  List<String> _pair(String a, String b) => [a, b]..sort();

  String _routeKey(String a, String b) {
    final pair = _pair(a, b);
    return 'trip:${Uri.encodeComponent(pair[0])}|'
        '${Uri.encodeComponent(pair[1])}';
  }

  int? travelMinutes(String from, String to) {
  if (from == to) return 0;

  final saved = _settings.get(_routeKey(from, to));

  if (saved is int) return saved;

  // Поддержка ранее сохранённых маршрутов.
  final oldKey = 'route:${_pair(from, to).join('|')}';
  final oldValue = _settings.get(oldKey);

  if (oldValue is int) return oldValue;

  // Пользователь ещё не указал время в пути.
  return null;
}

  Future<void> saveTravelMinutes(String from, String to, int minutes) async {
    if (from == to) throw const FormatException('Выбери два разных места');
    if (!places.contains(from) || !places.contains(to)) {
      throw const FormatException('Сначала добавь оба места');
    }
    if (minutes < 0 || minutes > 1440) {
      throw const FormatException('Введи время от 0 до 1440 минут');
    }

    await _settings.put(_routeKey(from, to), minutes);
  }

  List<SavedRoute> get routes {
    final result = <SavedRoute>[];
    final all = places;

    for (var i = 0; i < all.length; i++) {
      for (var j = i + 1; j < all.length; j++) {
        final minutes = travelMinutes(all[i], all[j]);
        if (minutes != null) {
          result.add((from: all[i], to: all[j], minutes: minutes));
        }
      }
    }
    return result;
  }

    String _dayHoursKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return 'dayHours:${date.year}-$month-$day';
  }

  ({int start, int end})? dayHours(DateTime date) {
    final saved = _settings.get(_dayHoursKey(date));
    if (saved is! List || saved.length != 2) return null;

    final start = saved[0];
    final end = saved[1];

    if (start is! int || end is! int) return null;
    if (start < 0 || end > 1440 || start >= end) return null;

    return (start: start, end: end);
  }

  Future<void> saveDayHours(DateTime date, int start, int end) async {
    if (start < 0 || end > 1440 || end <= start) {
      throw const FormatException('Конец дня должен быть позже начала');
    }

    await _settings.put(_dayHoursKey(date), [start, end]);
  }
}