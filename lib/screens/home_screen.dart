import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/task.dart';
import '../services/task_repository.dart';
import '../widgets/stat_item.dart';
import '../widgets/task_card.dart';
import '../widgets/section_header.dart';
import 'day_plan_screen.dart';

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
            tooltip: 'Предложить план дня',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DayPlanScreen(
                  repository: widget.repository,
                  date: _selectedDate,
                  ),
                  ),
            ),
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
      onEdit: () => _addTaskDialog(context, existing: task),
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

      Future<void> _addTaskDialog(BuildContext context, {Task? existing}) async {
    final editing = existing != null;

    var title = existing?.title ?? '';
    var note = existing?.comment ?? '';
    var minutesText = existing?.plannedMinutes.toString() ?? '';
    var difficulty = existing?.difficulty ?? Difficulty.medium;
    var date = existing?.deadline ?? _selectedDate;
    var flexible = existing?.isFlexible ?? true;
    String? place = existing?.place;

    final oldSlot = existing?.timeSlot;
    TimeOfDay? time = oldSlot == null ? null : TimeOfDay.fromDateTime(oldSlot);

    final oldPlace = existing?.place;

    final places = <String>{
      ...widget.repository.places,
      if (oldPlace != null && oldPlace.isNotEmpty) oldPlace,
    }.toList();
    String? error;
    var saving = false;

    // Ключ нужен, чтобы выбор «15 / 30 / 45 / 60» обновлял поле минут.
    var minutesRevision = 0;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) {
          Future<void> save() async {
            if (saving) return;

            final minutes = int.tryParse(minutesText.trim());
            final selectedTime = time;

            if (title.trim().isEmpty) {
              refresh(() => error = 'Введи название дела');
              return;
            }

            if (minutes == null || minutes <= 0) {
              refresh(() => error = 'Введи длительность больше нуля');
              return;
            }

            if (!flexible && selectedTime == null) {
              refresh(() => error = 'Выбери время начала дела');
              return;
            }

            final slot = flexible || selectedTime == null
                ? null
                : DateTime(
                    date.year,
                    date.month,
                    date.day,
                    selectedTime.hour,
                    selectedTime.minute,
                  );

            final task = Task(
              // При редактировании сохраняем ключ исходной записи в Hive.
              id: existing?.id ?? DateTime.now().toString(),
              title: title.trim(),
              comment: note.trim().isEmpty ? null : note.trim(),
              deadline: date,
              timeSlot: slot,
              isFlexible: flexible,
              plannedMinutes: minutes,
              difficulty: difficulty,
              place: place,
              isCompleted: existing?.isCompleted ?? false,
              actualMinutes: existing?.actualMinutes,
              topic: existing?.topic,
              kind: existing?.kind,
              predictedMinutes: existing?.predictedMinutes,
            );

            refresh(() {
              saving = true;
              error = null;
            });

            try {
              if (editing) {
                await widget.repository.editTask(task);
              } else {
                await widget.repository.addTask(task);
              }
            } catch (e) {
              if (context.mounted) {
                refresh(() {
                  saving = false;
                  error = 'Не удалось сохранить дело: $e';
                });
              }
              return;
            }

            if (dialogContext.mounted) {
              Navigator.pop(dialogContext, true);
            }
          }

          return AlertDialog(
            title: Text(editing ? 'Редактировать дело' : '✨ Новая задача'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    initialValue: title,
                    decoration: const InputDecoration(
                      labelText: 'Название дела',
                      hintText: 'Что нужно сделать?',
                      prefixIcon: Icon(Icons.title),
                    ),
                    onChanged: (value) => title = value,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: note,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Заметка',
                      prefixIcon: Icon(Icons.note_alt_outlined),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => note = value,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: place ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Место',
                      prefixIcon: Icon(Icons.place_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Можно сделать где угодно'),
                      ),
                      for (final name in places)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (value) {
                      place = value == null || value.isEmpty ? null : value;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      'Дата: ${date.day.toString().padLeft(2, '0')}.'
                      '${date.month.toString().padLeft(2, '0')}.${date.year}',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null && context.mounted) {
                        refresh(() => date = picked);
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Назначить точное время'),
                    value: !flexible,
                    onChanged: (value) => refresh(() => flexible = !value),
                  ),
                  if (!flexible)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule),
                      label: Text(time?.format(context) ?? 'Выбрать время'),
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: time ?? TimeOfDay.now(),
                        );
                        if (picked != null && context.mounted) {
                          refresh(() => time = picked);
                        }
                      },
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: ValueKey(minutesRevision),
                    initialValue: minutesText,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Сколько минут планируешь?',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => minutesText = value,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final value in [15, 30, 45, 60])
                        ActionChip(
                          label: Text('$value мин'),
                          onPressed: () {
                            refresh(() {
                              minutesText = value.toString();
                              minutesRevision++;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Difficulty>(
                    initialValue: difficulty,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Сложность',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final level in Difficulty.values)
                        DropdownMenuItem(
                          value: level,
                          child: Row(
                            children: [
                              Icon(level.icon, color: level.color, size: 20),
                              const SizedBox(width: 8),
                              Text(level.text),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) difficulty = value;
                    },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Отмена'),
              ),
              FilledButton(
                onPressed: saving ? null : save,
                child: Text(
                  saving ? 'Сохранение…' : (editing ? 'Сохранить' : 'Добавить'),
                ),
              ),
            ],
          );
        },
      ),
    );

    // При переносе задачи показываем дату, на которую её сохранили.
    if (saved == true && mounted && !DateUtils.isSameDay(_selectedDate, date)) {
      setState(() => _selectedDate = date);
    }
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
  
}
