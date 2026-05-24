import 'package:flutter/material.dart';
import '../models/task.dart';
import '../utils/formatters.dart';

class TaskCard extends StatelessWidget {
  final Task task;
  final VoidCallback onToggleComplete;
  final VoidCallback onDelete;
  final VoidCallback? onEditTime;
  final VoidCallback? onAddActualTime;

  const TaskCard({
    Key? key,
    required this.task,
    required this.onToggleComplete,
    required this.onDelete,
    this.onEditTime,
    this.onAddActualTime,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: ExpansionTile(
        leading: Icon(task.difficulty.icon, color: task.difficulty.color),
        title: Text(
          task.title,
          style: TextStyle(
            decoration: task.isCompleted ? TextDecoration.lineThrough : null,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (task.timeSlot != null && !task.isFlexible)
              Text(
                '🕐 ${formatTime(task.timeSlot!)} - ${formatTime(task.timeSlot!.add(Duration(minutes: task.plannedMinutes)))}',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            Text(
              '⏱ ${task.plannedMinutes} мин • ${task.difficulty.text} ${task.actualMinutes != null ? '| Факт: ${task.actualMinutes} мин' : ''}',
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!task.isFlexible && task.timeSlot != null && onEditTime != null)
              IconButton(
                icon: const Icon(Icons.access_time, size: 20),
                tooltip: 'Изменить время',
                onPressed: onEditTime,
              ),
            Checkbox(
              value: task.isCompleted,
              onChanged: (_) => onToggleComplete(),
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red, size: 20),
              onPressed: onDelete,
            ),
          ],
        ),
        children: [
          if (task.comment != null && task.comment!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.note_alt,
                        color: Colors.grey.shade700,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Заметка:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(task.comment!),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
