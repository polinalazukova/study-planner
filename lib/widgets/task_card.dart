import 'package:flutter/material.dart';

import '../models/task.dart';
import '../utils/formatters.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback onToggleComplete;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onEditTime;
  final VoidCallback? onAddActualTime;

  const TaskCard({
    super.key,
    required this.task,
    required this.onToggleComplete,
    required this.onDelete,
    this.onEdit,
    this.onEditTime,
    this.onAddActualTime,
  });

  @override
  Widget build(BuildContext context) {
    final slot = task.timeSlot;
    final topic = task.topic;
    final kind = task.kind;
    final actual = task.actualMinutes;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onEdit,
        leading: Icon(
          task.difficulty.icon,
          color: task.difficulty.color,
        ),
        title: Text(
          task.title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (topic != null)
              Text(kind == null || kind == topic ? topic : '$topic → $kind'),
            if (task.place != null) Text('Место: ${task.place}'),
            if (slot != null && !task.isFlexible)
              Text(
                '🕐 ${formatTime(slot)} – '
                '${formatTime(slot.add(Duration(minutes: task.plannedMinutes)))}',
              ),
            if (task.predictedMinutes != null)
              Text('Прогноз: ${task.predictedMinutes} мин'),
            Text(
              '⏱ ${task.plannedMinutes} мин • ${task.difficulty.text}'
              '${actual == null ? '' : ' | Факт: $actual мин'}',
            ),
            if (task.isCompleted && actual == null && onAddActualTime != null)
              TextButton(
                onPressed: onAddActualTime,
                child: const Text('Указать фактическое время'),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!task.isFlexible && slot != null && onEditTime != null)
              IconButton(
                tooltip: 'Изменить время',
                icon: const Icon(Icons.access_time, size: 20),
                onPressed: onEditTime,
              ),
            Checkbox(
              value: task.isCompleted,
              onChanged: (_) => onToggleComplete(),
            ),
            IconButton(
              tooltip: 'Удалить задачу',
              icon: const Icon(Icons.delete, color: Colors.red, size: 20),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}