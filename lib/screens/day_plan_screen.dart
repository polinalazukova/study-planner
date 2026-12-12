import 'package:flutter/material.dart';

import '../services/day_planner.dart';
import '../services/task_repository.dart';

class DayPlanScreen extends StatefulWidget {
  final TaskRepository repository;
  final DateTime date;

  const DayPlanScreen({
    super.key,
    required this.repository,
    required this.date,
  });

  @override
  State<DayPlanScreen> createState() => _DayPlanScreenState();
}

class _DayPlanScreenState extends State<DayPlanScreen> {
  TaskRepository get repo => widget.repository;

  String clock(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:'
      '${(minute % 60).toString().padLeft(2, '0')}';

    Future<void> choosePlaceToRemove() async {
    final places = repo.places.where((place) => place != 'Дом').toList();
    if (places.isEmpty) return;

    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Какое место удалить?'),
        children: [
          for (final place in places)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, place),
              child: Text(place),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
        ],
      ),
    );

    if (selected == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Удалить место «$selected»?'),
        content: const Text(
          'Место исчезнет из списка для новых задач. '
          'Ранее записанные дела сохранятся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await repo.deletePlace(selected);
      if (mounted) setState(() {});
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось удалить место')),
      );
    }
  }

  Future<void> addPlace() async {
    var name = '';
    String? error;

    final added = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Новое место'),
          content: TextField(
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Название места',
              hintText: 'Например, Теннис',
              errorText: error,
            ),
            onChanged: (value) => name = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await repo.addPlace(name);
                  if (dialog.mounted) Navigator.pop(dialog, true);
                } on FormatException catch (e) {
                  if (context.mounted) {
                    refresh(() => error = e.message.toString());
                  }
                }
              },
              child: const Text('Добавить'),
            ),
          ],
        ),
      ),
    );

    if (added == true && mounted) setState(() {});
  }

  Future<void> editRoute({SavedRoute? existing}) async {
    final places = repo.places;
    var from = existing?.from ?? places.first;
    var to = existing?.to ?? places.firstWhere((item) => item != from);

    final controller = TextEditingController(
      text: repo.travelMinutes(from, to)?.toString() ?? '',
    );
    String? error;

    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (context, refresh) {
            void changePlaces(String newFrom, String newTo) {
              refresh(() {
                from = newFrom;
                to = newTo;
                controller.text =
                    repo.travelMinutes(from, to)?.toString() ?? '';
                error = null;
              });
            }

            return AlertDialog(
              title: Text(existing == null ? 'Маршрут' : 'Изменить маршрут'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Между какими местами?'),
                    DropdownButton<String>(
                      value: from,
                      isExpanded: true,
                      items: [
                        for (final place in places)
                          DropdownMenuItem(value: place, child: Text(place)),
                      ],
                      onChanged: existing != null
                          ? null
                          : (value) {
                              if (value == null) return;
                              final nextTo = value == to ? from : to;
                              changePlaces(value, nextTo);
                            },
                    ),
                    DropdownButton<String>(
                      value: to,
                      isExpanded: true,
                      items: [
                        for (final place in places.where((p) => p != from))
                          DropdownMenuItem(value: place, child: Text(place)),
                      ],
                      onChanged: existing != null
                          ? null
                          : (value) {
                              if (value != null) changePlaces(from, value);
                            },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Время в одну сторону, мин',
                        helperText: 'Одинаково туда и обратно',
                        errorText: error,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Отмена'),
                ),
                FilledButton(
                  onPressed: () async {
                    final minutes = int.tryParse(controller.text.trim());
                    if (minutes == null || minutes < 0 || minutes > 1440) {
                      refresh(() => error = 'Введи число от 0 до 1440');
                      return;
                    }
                    await repo.saveTravelMinutes(from, to, minutes);
                    if (dialog.mounted) Navigator.pop(dialog, true);
                  },
                  child: const Text('Сохранить'),
                ),
              ],
            );
          },
        ),
      );

      if (saved == true && mounted) setState(() {});
    } finally {
      // Даём диалогу завершить анимацию закрытия перед очисткой поля.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      controller.dispose();
    }
  }

    Future<void> chooseDayHours() async {
    final old = repo.dayHours(widget.date);
    final now = TimeOfDay.now();

    TimeOfDay toTime(int value) =>
        TimeOfDay(hour: value ~/ 60, minute: value % 60);

    final from = await showTimePicker(
      context: context,
      initialTime: old == null ? now : toTime(old.start),
      helpText: 'Во сколько начинается твой день?',
    );
    if (from == null || !mounted) return;

    final start = from.hour * 60 + from.minute;
    final suggestedEnd = (start + 8 * 60).clamp(0, 1439).toInt();

    final until = await showTimePicker(
      context: context,
      initialTime: old != null && old.end > start
          ? toTime(old.end)
          : toTime(suggestedEnd),
      helpText: 'Во сколько заканчивается твой день?',
    );
    if (until == null || !mounted) return;

    final end = until.hour * 60 + until.minute;

    if (end <= start) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Конец дня должен быть позже начала')),
      );
      return;
    }

    await repo.saveDayHours(widget.date, start, end);
    if (mounted) setState(() {});
  }

  Widget planCard(PlanLine line) {
    final colors = Theme.of(context).colorScheme;
    final road = line.isTravel;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: road
          ? colors.surfaceContainerLow
          : colors.primaryContainer.withAlpha(100),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 54,
              child: Column(
                children: [
                  Text(
                    clock(line.start),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    clock(line.end),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              road ? Icons.directions_walk : Icons.event_note,
              color: road ? colors.onSurfaceVariant : colors.primary,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.text,
                    style: TextStyle(
                      fontWeight: road ? FontWeight.normal : FontWeight.w600,
                    ),
                  ),
                  if (line.place != null)
                    Text(
                      line.place!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (road)
                    Text(
                      'Дорога · ${line.end - line.start} мин',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hours = repo.dayHours(widget.date);
    final now = DateTime.now();
    final today = DateUtils.isSameDay(now, widget.date);
    final date = widget.date;

    final plan = hours == null
        ? null
        : DayPlanner.build(
            tasks: repo.getTasksForDay(date),
            travel: repo.travelMinutes,
            start: hours.start,
            end: hours.end,
            earliestFlexible: today ? now.hour * 60 + now.minute : null,
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('План на день'),
        centerTitle: true,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
            children: [
              Text(
                '${date.day.toString().padLeft(2, '0')}.'
                '${date.month.toString().padLeft(2, '0')}.${date.year}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Center(
                child: OutlinedButton.icon(
                  onPressed: chooseDayHours,
                  icon: const Icon(Icons.schedule),
                  label: Text(
                    hours == null
                        ? 'Задать часы дня'
                        : '${clock(hours.start)} – ${clock(hours.end)} · изменить',
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Card(
                elevation: 0,
                child: ExpansionTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Row(
  children: [
    const Expanded(
      child: Text('Места и дорога'),
    ),
    PopupMenuButton<String>(
      tooltip: 'Действия с местами',
      icon: const Icon(Icons.more_vert, size: 20),
      onSelected: (value) async {
        if (value == 'delete') {
          await choosePlaceToRemove();
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'delete',
          enabled: repo.places.any((place) => place != 'Дом'),
          child: const Text('Удалить место'),
        ),
      ],
    ),
  ],
),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  children: [
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final place in repo.places)
                          Chip(label: Text(place)),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: addPlace,
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: const Text('Добавить место'),
                        ),
                        TextButton.icon(
                          onPressed: repo.places.length >= 2
                              ? () => editRoute()
                              : null,
                          icon: const Icon(Icons.add_road),
                          label: const Text('Добавить маршрут'),
                        ),
                      ],
                    ),
                    for (final route in repo.routes)
                      ListTile(
                        title: Text('${route.from} ↔ ${route.to}'),
                        trailing: Text('${route.minutes} мин'),
                        onTap: () => editRoute(existing: route),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              if (plan == null)
                const Text(
                  'Выбери начало и конец дня, чтобы составить расписание.',
                  textAlign: TextAlign.center,
                )
              else ...[
                if (plan.lines.isEmpty && plan.warnings.isEmpty)
                  const Text('На этот день нет задач.', textAlign: TextAlign.center),
                for (final line in plan.lines) planCard(line),
                for (final warning in plan.warnings)
                  ListTile(
                    leading: const Icon(Icons.info_outline, color: Colors.orange),
                    title: Text(warning),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}