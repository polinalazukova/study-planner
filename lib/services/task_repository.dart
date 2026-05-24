import 'package:hive_flutter/hive_flutter.dart';
import '../models/task.dart';

class TaskRepository {
  late Box _box;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox('tasks');
  }

  Box get box => _box;

  // Добавить задачу
  Future<void> addTask(Task task) async {
    await _box.put(task.id, task.toMap());
  }

  // Получить все задачи
  List<Task> getAllTasks() {
    return _box.values.map((e) => Task.fromMap(e)).toList();
  }

  // Обновить задачу
  Future<void> updateTask(Task task) async {
    await _box.put(task.id, task.toMap());
  }

  // Удалить задачу
  Future<void> deleteTask(String id) async {
    await _box.delete(id);
  }

  // Задачи на конкретный день
  List<Task> getTasksForDay(DateTime date) {
    return getAllTasks().where((task) {
      return task.deadline.year == date.year &&
          task.deadline.month == date.month &&
          task.deadline.day == date.day;
    }).toList();
  }

  // Статистика на день
  Map<String, int> getDayStats(DateTime date) {
    final tasks = getTasksForDay(date);
    return {
      'planned': tasks.length,
      'completed': tasks.where((t) => t.isCompleted).length,
    };
  }
}
