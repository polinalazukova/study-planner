import '../models/task.dart';

typedef PlanLine = ({
  int start,
  int end,
  String text,
  String? place,
  bool isTravel,
});

typedef DaySuggestion = ({
  List<PlanLine> lines,
  List<String> warnings,
});

typedef TravelTime = int? Function(String from, String to);

class _Gap {
  _Gap({
    required this.cursor,
    required this.limit,
    required this.place,
    required this.destination,
  });

  int cursor;
  final int limit;
  String place;
  final String? destination;
  final lines = <PlanLine>[];
}

class DayPlanner {
  static DaySuggestion build({
    required List<Task> tasks,
    required TravelTime travel,
    required int start,
    required int end,
    int? earliestFlexible,
    String initialPlace = 'Дом',
  }) {
    final warnings = <String>{};
    final fixedLines = <PlanLine>[];
    final gaps = <_Gap>[];

    int fixedStart(Task task) =>
        task.timeSlot!.hour * 60 + task.timeSlot!.minute;

    final fixed = tasks
        .where((t) => !t.isFlexible && t.timeSlot != null)
        .toList()
      ..sort((a, b) => fixedStart(a).compareTo(fixedStart(b)));

    final flexible = tasks
        .where((t) =>
            !t.isCompleted && (t.isFlexible || t.timeSlot == null))
        .toList();

    bool isErrand(Task task) =>
        task.topic == 'Покупки' && task.kind == 'Продукты';

    // Сначала размещаем обычные дела. Они тоже могут создать
    // возможность зайти в магазин по дороге.
    final ordered = [
      ...flexible.where((task) => !isErrand(task)),
      ...flexible.where(isErrand),
    ];

    var cursor = start;
    var place = initialPlace;

    for (final task in fixed) {
      final begins = fixedStart(task);
      final duration = task.plannedMinutes > 0 ? task.plannedMinutes : 1;
      final finishes = begins + duration;

      fixedLines.add((
        start: begins,
        end: finishes,
        text: task.title,
        place: task.place,
        isTravel: false,
      ));

      if (begins < start || finishes > end) {
        warnings.add('«${task.title}» выходит за выбранные часы дня.');
      }

      if (finishes <= start) continue;
      if (begins >= end) continue;

      if (begins >= cursor) {
        gaps.add(_Gap(
          cursor: cursor,
          limit: begins,
          place: place,
          destination: task.place,
        ));
      } else if (cursor > start || begins >= start) {
        warnings.add('Проверь пересечение времени у «${task.title}».');
      }

      if (finishes >= cursor) {
        cursor = finishes;
        place = task.place ?? place;
      }
    }

    if (cursor < end) {
      gaps.add(_Gap(
        cursor: cursor,
        limit: end,
        place: place,
        destination: null,
      ));
    }

    for (final task in ordered) {
      final errand = isErrand(task);
      if (errand && task.place == null) {
        warnings.add('Для «${task.title}» выбери место магазина.');
        continue;
      }

      final estimate = task.predictedMinutes ?? task.plannedMinutes;
      final minutes = estimate > 0 ? estimate : 1;

      _Gap? best;
      var bestStart = 0;
      var bestRoad = 0;
      var bestExtra = 1 << 30;
      var hasOuting = false;
      final missing = <String>{};

      for (final gap in gaps) {
        final available = earliestFlexible != null &&
                earliestFlexible > gap.cursor
            ? earliestFlexible
            : gap.cursor;

        if (available + minutes > gap.limit) continue;

        // Покупка не должна становиться причиной отдельного выхода из дома.
        if (errand && gap.place == initialPlace) continue;
        hasOuting = true;

        final target = task.place ?? gap.place;
        final before = travel(gap.place, target);
        final destination = gap.destination;
        final after =
            destination == null ? 0 : travel(target, destination);

        if (before == null || after == null) {
          if (before == null) missing.add('${gap.place} ↔ $target');
          if (after == null && destination != null) {
            missing.add('$target ↔ $destination');
          }
          continue;
        }

        if (available + before + minutes + after > gap.limit) continue;

        // Сравниваем дорогу через новое дело с прямым маршрутом.
        // После последнего дела дня используем дорогу домой для
        // сравнения вариантов, когда обе длительности известны.
        final reference = destination ?? initialPlace;
        final direct = travel(gap.place, reference);
        final onward = travel(target, reference);
        final extra = direct != null && onward != null
            ? before + onward - direct
            : before + after;

        if (best == null ||
            extra < bestExtra ||
            (extra == bestExtra && available + before < bestStart + bestRoad)) {
          best = gap;
          bestStart = available;
          bestRoad = before;
          bestExtra = extra;
        }
      }

      if (best == null) {
        if (missing.isNotEmpty) {
          warnings.add(
            'Для «${task.title}» проверь маршруты: ${missing.join(', ')}.',
          );
        } else if (errand && !hasOuting) {
          warnings.add(
            '«${task.title}»: нет подходящего окна после дела вне дома.',
          );
        } else {
          warnings.add('«${task.title}» не помещается с учётом дороги.');
        }
        continue;
      }

      final target = task.place ?? best.place;
      if (bestRoad > 0) {
        best.lines.add((
          start: bestStart,
          end: bestStart + bestRoad,
          text: '${best.place} → $target',
          place: null,
          isTravel: true,
        ));
      }

      final begins = bestStart + bestRoad;
      best.lines.add((
        start: begins,
        end: begins + minutes,
        text: task.title,
        place: task.place,
        isTravel: false,
      ));

      best.cursor = begins + minutes;
      best.place = target;
    }

        final lines = [...fixedLines];
    const minUsefulHomeStay = 30;

    void addTravel(String from, String to, int departure, int minutes) {
      if (minutes <= 0) return;
      lines.add((
        start: departure,
        end: departure + minutes,
        text: '$from → $to',
        place: null,
        isTravel: true,
      ));
    }

    void addFreeTime(String at, int from, int to) {
      if (to <= from) return;
      lines.add((
        start: from,
        end: to,
        text: at == initialPlace
            ? 'Свободное время дома · ${to - from} мин'
            : 'Свободное время · ${to - from} мин',
        place: at,
        isTravel: false,
      ));
    }

    for (final gap in gaps) {
      lines.addAll(gap.lines);

      final from = gap.place;
      final to = gap.destination;
      final ready = gap.cursor;
      final deadline = gap.limit;

      // Если следующего фиксированного дела с известным местом нет,
      // здесь не добавляем поездку с выдуманным назначением.
      if (to == null) continue;

      if (from == to && from == initialPlace) {
        addFreeTime(initialPlace, ready, deadline);
        continue;
      }

      // Следующее дело дома: выходим сразу после предыдущего дела.
      if (to == initialPlace) {
        final homeRoad = travel(from, initialPlace);
        if (homeRoad == null) {
          warnings.add('Укажи время дороги: $from ↔ $initialPlace.');
          continue;
        }

        if (ready + homeRoad > deadline) {
          warnings.add('Не хватает времени на дорогу: $from → $initialPlace.');
          continue;
        }

        addTravel(from, initialPlace, ready, homeRoad);
        addFreeTime(initialPlace, ready + homeRoad, deadline);
        continue;
      }

      // Между двумя делами вне дома проверяем вариант с возвращением домой.
      if (from != initialPlace) {
        final roadHome = travel(from, initialPlace);
        final roadFromHome = travel(initialPlace, to);

        if (roadHome != null && roadFromHome != null) {
          final arrivalHome = ready + roadHome;
          final leaveHome = deadline - roadFromHome;

          if (leaveHome - arrivalHome >= minUsefulHomeStay) {
            addTravel(from, initialPlace, ready, roadHome);
            addFreeTime(initialPlace, arrivalHome, leaveHome);
            addTravel(initialPlace, to, leaveHome, roadFromHome);
            continue;
          }
        }
      }

      // Заезжать домой невыгодно: оставляем прямой маршрут
      // и явно показываем время до выхода.
      final directRoad = travel(from, to);
      if (directRoad == null) {
        warnings.add('Укажи время дороги: $from ↔ $to.');
        continue;
      }

      final departure = deadline - directRoad;
      if (departure < ready) {
        warnings.add('Не хватает времени на дорогу: $from → $to.');
        continue;
      }

      addFreeTime(from, ready, departure);
      addTravel(from, to, departure, directRoad);
    }

    lines.sort((a, b) => a.start.compareTo(b.start));
    return (lines: lines, warnings: warnings.toList());
  }
}