import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/task.dart';
import '../services/task_repository.dart';
import '../widgets/stat_item.dart';
import '../widgets/task_card.dart';
import '../widgets/section_header.dart';
import '../utils/formatters.dart';

class HomeScreen extends StatefulWidget {
  final TaskRepository repository;
  const HomeScreen({Key? key, required this.repository}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('📚 Учебный план'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: () => _selectDate(context),
          ),
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'ML-рекомендации (скоро!)',
            onPressed: () => _showMLRecommendations(context),
          ),
        ],
      ),
      body: ValueListenableBuilder(
        valueListenable: widget.repository.box.listenable(),
        builder: (context, box, _) {
          final tasksForDay = widget.repository.getTasksForDay(_selectedDate);
          final stats = widget.repository.getDayStats(_selectedDate);

          final scheduledTasks =
              tasksForDay
                  .where((t) => !t.isFlexible && t.timeSlot != null)
                  .toList()
                ..sort((a, b) => a.timeSlot!.compareTo(b.timeSlot!));

          final flexibleTasks = tasksForDay
              .where((t) => t.isFlexible || t.timeSlot == null)
              .toList();

          return Column(
            children: [
              _buildStatsCard(stats['planned']!, stats['completed']!),
              Expanded(child: _buildTaskList(scheduledTasks, flexibleTasks)),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTaskDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Задача'),
      ),
    );
  }

  // ⭐ Карточка со статистикой
  Widget _buildStatsCard(int planned, int completed) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.calendar_today, color: Colors.indigo),
              const SizedBox(width: 8),
              Text(
                '${_selectedDate.day}.${_selectedDate.month}.${_selectedDate.year}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              StatItem(
                label: 'Запланировано',
                value: '$planned',
                icon: Icons.assignment,
              ),
              const SizedBox(width: 40),
              StatItem(
                label: 'Выполнено',
                value: '$completed',
                icon: Icons.check_circle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskList(List<Task> scheduled, List<Task> flexible) {
    if (scheduled.isEmpty && flexible.isEmpty) {
      return const Center(child: Text('На этот день задач нет 🎯'));
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 80),
      children: [
        if (scheduled.isNotEmpty) ...[
          SectionHeader(
            title: 'Расписание',
            count: scheduled.length,
            icon: Icons.schedule,
          ),
          ...scheduled.map((task) => _buildTaskCard(task)),
        ],
        if (flexible.isNotEmpty) ...[
          SectionHeader(
            title: '📋 Сделать сегодня',
            count: flexible.length,
            icon: Icons.checklist,
          ),
          ...flexible.map((task) => _buildTaskCard(task)),
        ],
      ],
    );
  }

  Widget _buildTaskCard(Task task) {
    return TaskCard(
      task: task,
      onToggleComplete: () {
        setState(() {
          task.isCompleted = !task.isCompleted;
          if (task.isCompleted && task.actualMinutes == null) {
            _showActualTimeDialog(task);
          }
        });
        widget.repository.updateTask(task);
      },
      onDelete: () => widget.repository.deleteTask(task.id),
      onEditTime: task.timeSlot != null ? () => _editTimeDialog(task) : null,
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _addTaskDialog(BuildContext context) {
    final titleController = TextEditingController();
    final commentController = TextEditingController();
    final plannedMinutesController = TextEditingController();
    Difficulty selectedDifficulty = Difficulty.medium;
    TimeOfDay? selectedTime;
    bool isFlexible = true;

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('✨ Новая задача'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    hintText: 'Что нужно сделать?',
                    prefixIcon: Icon(Icons.title),
                  ),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: commentController,
                  decoration: const InputDecoration(
                    hintText: 'Заметка (необязательно)',
                    prefixIcon: Icon(Icons.note_alt),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 20),
                    const SizedBox(width: 8),
                    const Text('Точное время нужно?'),
                    const Spacer(),
                    Switch(
                      value: !isFlexible,
                      onChanged: (val) {
                        setDialogState(() => isFlexible = !val);
                      },
                    ),
                  ],
                ),
                if (!isFlexible) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('🕐 Время: '),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.now(),
                            );
                            if (picked != null) {
                              setDialogState(() => selectedTime = picked);
                            }
                          },
                          child: Text(
                            selectedTime != null
                                ? '${selectedTime!.hour.toString().padLeft(2, '0')}:${selectedTime!.minute.toString().padLeft(2, '0')}'
                                : 'Выбрать',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 15),
                Row(
                  children: [
                    const Text('⏱ Минут: '),
                    Expanded(
                      child: TextField(
                        controller: plannedMinutesController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'Введи время (например, 13)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [15, 30, 45, 60].map((mins) {
                    return ChoiceChip(
                      label: Text('$mins мин'),
                      selected: false,
                      onSelected: (selected) {
                        if (selected) {
                          setDialogState(() {
                            plannedMinutesController.text = mins.toString();
                          });
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    const Text('📊 Сложность: '),
                    Expanded(
                      child: DropdownButton<Difficulty>(
                        value: selectedDifficulty,
                        isExpanded: true,
                        items: Difficulty.values.map((diff) {
                          return DropdownMenuItem(
                            value: diff,
                            child: Row(
                              children: [
                                Icon(diff.icon, color: diff.color, size: 20),
                                const SizedBox(width: 8),
                                Text(diff.text),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedDifficulty = val);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () {
                if (titleController.text.isNotEmpty &&
                    plannedMinutesController.text.isNotEmpty) {
                  final plannedMins =
                      int.tryParse(plannedMinutesController.text) ?? 30;
                  DateTime? timeSlot;
                  if (!isFlexible && selectedTime != null) {
                    timeSlot = DateTime(
                      _selectedDate.year,
                      _selectedDate.month,
                      _selectedDate.day,
                      selectedTime!.hour,
                      selectedTime!.minute,
                    );
                  }
                  final task = Task(
                    id: DateTime.now().toString(),
                    title: titleController.text,
                    comment: commentController.text.isNotEmpty
                        ? commentController.text
                        : null,
                    deadline: _selectedDate,
                    timeSlot: timeSlot,
                    isFlexible: isFlexible,
                    plannedMinutes: plannedMins,
                    difficulty: selectedDifficulty,
                  );
                  widget.repository.addTask(task);
                  Navigator.pop(context);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Заполни название и время')),
                  );
                }
              },
              child: const Text('Добавить'),
            ),
          ],
        ),
      ),
    );
  }

  // ⭐ Диалог изменения времени
  void _editTimeDialog(Task task) {
    TimeOfDay? selectedTime = TimeOfDay.fromDateTime(task.timeSlot!);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('🕐 Изменить время'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton.icon(
              onPressed: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: selectedTime!,
                );
                if (picked != null) {
                  selectedTime = picked;
                }
              },
              icon: const Icon(Icons.access_time),
              label: Text(
                selectedTime != null
                    ? '${selectedTime!.hour.toString().padLeft(2, '0')}:${selectedTime!.minute.toString().padLeft(2, '0')}'
                    : 'Выбрать',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              if (selectedTime != null) {
                setState(() {
                  task.timeSlot = DateTime(
                    task.deadline.year,
                    task.deadline.month,
                    task.deadline.day,
                    selectedTime!.hour,
                    selectedTime!.minute,
                  );
                  task.isFlexible = false;
                });
                widget.repository.updateTask(task);
                Navigator.pop(context);
              }
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  void _showActualTimeDialog(Task task) {
    final controller = TextEditingController(
      text: task.plannedMinutes.toString(),
    );

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('⏱ Сколько времени заняло?'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Минуты'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final minutes =
                  int.tryParse(controller.text) ?? task.plannedMinutes;
              setState(() => task.actualMinutes = minutes);
              widget.repository.updateTask(task);
              Navigator.pop(context);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  // ⭐ Диалог ML-рекомендаций (заглушка)
  void _showMLRecommendations(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: Colors.amber),
            SizedBox(width: 8),
            Text('🤖 ML-рекомендации'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Эта функция будет доступна позже',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            Text('• Прогноз времени на основе истории'),
            Text('• Рекомендации по лучшему времени'),
            Text('• Предупреждения о перегрузке'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Понятно'),
          ),
        ],
      ),
    );
  }
}
