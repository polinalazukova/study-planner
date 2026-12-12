import 'dart:math' as math;

import '../models/task.dart';

typedef Activity = ({String topic, String kind});
typedef TaskForecast = ({Activity activity, int? minutes});

class TaskForecaster {
  // Один пример автоматически покрывает многие формы слов.
  // Например, «книга» покрывает «книгу», «книгой», «книги».
  static const _examples = <String, Map<String, List<String>>>{
    'Досуг': {
      'Чтение': [
        'книга',
        'чтение',
        'читать',
        'почитать',
        'прочитать',
        'дочитать',
        'почитать книгу',
        'чтение книги',
      ],
      'Просмотр фильма': [
        'фильм',
        'кино',
        'сериал',
        'посмотреть фильм',
        'смотреть сериал',
      ],
      'Прогулка': ['прогулка', 'погулять', 'пройтись по парку'],
    },
    'Готовка': {
      'Завтрак': ['завтрак', 'позавтракать', 'приготовить завтрак'],
      'Обед': ['обед', 'пообедать', 'готовить обед'],
      'Ужин': ['ужин', 'поужинать', 'приготовить ужин'],
      'Выпечка': ['выпечка', 'испечь пирог', 'испечь печенье'],
      'Приготовление блюда': [
        'готовка',
        'омлет',
        'сварить суп',
        'приготовить омлет',
        'сварить кашу',
      ],
    },
    'Спорт': {
      'Теннис': ['теннис', 'теннисная тренировка', 'поиграть в теннис'],
      'Тренировка в зале': [
        'зал',
        'спортзал',
        'тренажерный зал',
        'тренировка в зале',
        'силовая тренировка',
      ],
      'Бег': ['бег', 'пробежка', 'побегать'],
      'Плавание': ['бассейн', 'плавание', 'поплавать'],
    },
    'Учёба': {
      'Занятия в институте': [
        'институт',
        'университет',
        'лекция',
        'занятия в институте',
        'пары в университете',
      ],
      'Занятия в школе': ['школа', 'уроки в школе'],
      'Домашнее задание': [
        'домашка',
        'домашнее задание',
        'решить задачи',
      ],
      'Лабораторная работа': ['лабораторная', 'лабораторная работа'],
      'Подготовка к экзамену': [
        'экзамен',
        'подготовка к экзамену',
        'учить билеты',
      ],
    },
    'Покупки': {
      'Продукты': [
        'продукты',
        'магазин продуктов',
        'за продуктами',
        'за хлебом',
      ],
      'Получение заказа': [
        'забрать заказ',
        'получить посылку',
        'пункт выдачи',
      ],
    },
    'Дом': {
      'Уборка': ['уборка', 'убрать квартиру', 'помыть пол'],
      'Стирка': ['стирка', 'постирать белье'],
    },
    'Транспорт': {
      'Автосервис': [
        'автосервис',
        'отвезти машину в сервис',
        'техосмотр',
      ],
      'Шиномонтаж': ['шиномонтаж', 'замена шин'],
    },
    'Музыка': {
      'Вокал': ['вокал', 'занятие вокалом', 'пение', 'распевка'],
      'Гитара': ['гитара', 'поиграть на гитаре'],
      'Фортепиано': ['фортепиано', 'пианино'],
    },
    'Работа': {
      'Встреча': ['совещание', 'рабочая встреча'],
      'Созвон': ['созвон', 'созвониться с коллегами'],
      'Отчёт': ['отчет', 'подготовить отчет'],
    },
  };

  static final _wordPattern = RegExp(r'[а-яa-z0-9]+');
  static final _vowel = RegExp(r'[аеиоуыэюя]');

  // Предлоги и общие слова сами по себе не определяют занятие.
  static const _stopWords = {
    'в', 'во', 'к', 'ко', 'на', 'по', 'за', 'из', 'с', 'со',
    'у', 'о', 'об', 'и', 'а', 'для', 'до', 'от', 'после',
    'мне', 'себе', 'надо', 'нужно', 'хочу', 'сегодня', 'завтра',
    'сходить', 'пойти', 'заняться', 'позаниматься',
  };

  // У существительных удаляем падежные окончания. Более длинные
  // варианты стоят первыми, чтобы «книгами» и «книга» дали «книг».
  static final _ending = RegExp(
    r'(иями|ями|ами|ией|иям|ием|иях|'
    r'его|ого|ему|ому|ыми|ими|'
    r'ую|юю|ая|яя|ое|ее|ые|ие|ый|ий|'
    r'ей|ой|ий|ью|ия|ья|ию|ью|ие|ье|'
    r'ов|ев|ам|ям|ах|ях|ом|ем|ым|им|ых|их|'
    r'а|я|ы|и|у|ю|е|о|ь)$',
  );

  static final _verbEnding = RegExp(
    r'(ировать|овать|евать|ать|ять|ить|еть|уть|'
    r'али|яли|или|ели|ала|яла|ила|ела|ало|яло|ило|ело|'
    r'ают|яют|уют|ует|ует|ает|яет|ишь|ите|'
    r'ешь|ете|ают|яют|ят|'
    r'ал|ял|ил|ел)$',
  );

  static String _stem(String word) {
    if (word.length <= 3 || !RegExp(r'^[а-я]+$').hasMatch(word)) {
      return word;
    }

    // Окончание снимается только после первой гласной.
    final vowel = _vowel.firstMatch(word);
    if (vowel == null) return word;

    final prefix = word.substring(0, vowel.end);
    var tail = word.substring(vowel.end);

    tail = tail.replaceFirst(RegExp(r'(ся|сь)$'), '');

    // Безударные окончания существительных и личные окончания
    // глаголов частично совпадают. Здесь намеренно используется
    // лёгкий алгоритм, пригодный для коротких названий дел.
    final verb = _verbEnding.firstMatch(tail);
    if (verb != null) {
      tail = tail.substring(0, verb.start);
    } else {
      tail = tail.replaceFirst(_ending, '');
    }

    final result = prefix + tail;
    return result.length >= 2 ? result : word;
  }

  static List<String> _words(String text) => _wordPattern
      .allMatches(text.toLowerCase().replaceAll('ё', 'е'))
      .map((match) => match.group(0)!)
      .toList();

  static Set<String> _features(String text) => {
        for (final word in _words(text))
          if (!_stopWords.contains(word)) _stem(word),
      };

  static double _similarity(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    return a.intersection(b).length / math.sqrt(a.length * b.length);
  }

  static final _catalog = [
    for (final topic in _examples.entries)
      for (final kind in topic.value.entries)
        for (final example in kind.value)
          (
            activity: (topic: topic.key, kind: kind.key),
            features: _features(example),
          ),
  ];

  static final _groceries = _features(
    'продукты хлеб молоко яйца сыр овощи фрукты крупа '
    'кефир масло помидоры огурцы мясо рыба картофель',
  );

  static final _meals = <String, String>{
    _stem('завтрак'): 'Завтрак',
    _stem('обед'): 'Обед',
    _stem('ужин'): 'Ужин',
  };

  static Activity classify(String title, String note, Iterable<Task> history) {
    final words = _words(title);
    final titleFeatures = _features(title);
    final noteFeatures = _features(note);

    // Это правило проверяем первым: «покупала книгу» остаётся покупкой.
    final buying = words.any(
      (word) => word.startsWith('купить') ||
          RegExp(r'^куп(лю|и|ил|ила|или|им|ят|ишь|ите)$').hasMatch(word) ||
          word.startsWith('покупа') ||
          word == 'покупка' ||
          word.startsWith('закуп'),
    );

    if (buying) {
      final food = titleFeatures.intersection(_groceries).isNotEmpty;
      return (
        topic: 'Покупки',
        kind: food ? 'Продукты' : 'Покупка товара',
      );
    }

    // Явно названный приём пищи важнее конкретного блюда в заметке.
    final cooking = words.any(
      (w) => w.startsWith('готов') ||
          w.startsWith('приготов') ||
          w.startsWith('свар') ||
          w.startsWith('сдела'),
    );

    for (final feature in titleFeatures) {
      final meal = _meals[feature];
      if (meal != null && (titleFeatures.length == 1 || cooking)) {
        return (topic: 'Готовка', kind: meal);
      }
    }

    Activity? best;
    var bestScore = 0.0;

    void consider(Activity activity, Set<String> example) {
      final score = _similarity(titleFeatures, example);
      if (score > bestScore) {
        bestScore = score;
        best = activity;
      }
    }

    for (final row in _catalog) {
      consider(row.activity, row.features);
    }

    // История позволяет использовать формулировки самого пользователя.
    for (final past in history) {
      if (past.topic == null || past.kind == null) continue;
      consider(
        (topic: past.topic!, kind: past.kind!),
        _features(past.title),
      );
    }

    if (best != null && bestScore >= 0.45) return best!;

    // Заметка может подсказать вид дела при общем названии.
    // Слова «фильм» в заметке недостаточно, чтобы переопределить
    // уже распознанное дело «купить продукты».
    if (noteFeatures.isNotEmpty) {
      Activity? fromNote;
      var noteScore = 0.0;

      for (final row in _catalog) {
        final score = _similarity(noteFeatures, row.features);
        if (score > noteScore) {
          noteScore = score;
          fromNote = row.activity;
        }
      }

      if (fromNote != null && noteScore >= 0.60) return fromNote;
    }

    final meaningful = words.where((w) => !_stopWords.contains(w)).join(' ');
    final kind = meaningful.isEmpty
        ? 'Новое дело'
        : meaningful[0].toUpperCase() + meaningful.substring(1);

    return (topic: 'Другие дела', kind: kind);
  }

  static double _difficultyFactor(Difficulty level) {
    switch (level) {
      case Difficulty.easy:
        return 0.8;
      case Difficulty.medium:
        return 1.0;
      case Difficulty.hard:
        return 1.3;
    }
  }

  static TaskForecast forecast(Task task, List<Task> history) {
    final previous = history.where((past) => past.id != task.id).toList();
    final note = task.comment ?? '';
    final activity = classify(task.title, note, previous);

    final queryTitle = _features(task.title);
    final queryNote = _features(note);

    final neighbors = <({
      double noteSimilarity,
      double weight,
      double minutes,
    })>[];

    for (final past in previous) {
      final actual = past.actualMinutes;

      if (!past.isCompleted || actual == null || actual <= 0) continue;
      if (past.topic != activity.topic || past.kind != activity.kind) continue;

      final titleScore = _similarity(queryTitle, _features(past.title));
      final noteScore = _similarity(queryNote, _features(past.comment ?? ''));
      final distance = (past.difficulty.index - task.difficulty.index).abs();

      final weight = (0.3 + titleScore + 2 * noteScore) / (1 + 0.4 * distance);

      // Пересчитываем длительность с прежней сложности на текущую.
      // Тяжёлое → тяжёлое: коэффициент равен 1.
      final adjustedMinutes = actual *
          _difficultyFactor(task.difficulty) /
          _difficultyFactor(past.difficulty);

      neighbors.add((
        noteSimilarity: noteScore,
        weight: weight,
        minutes: adjustedMinutes,
      ));
    }

    if (neighbors.any((row) => row.noteSimilarity >= 0.45)) {
      neighbors.removeWhere((row) => row.noteSimilarity < 0.45);
    }

    neighbors.sort((a, b) => b.weight.compareTo(a.weight));

    var total = 0.0;
    var totalWeight = 0.0;

    for (final row in neighbors.take(5)) {
      total += row.minutes * row.weight;
      totalWeight += row.weight;
    }

    return (
      activity: activity,
      minutes: totalWeight == 0
          ? null
          : math.max(1, (total / totalWeight).round()),
    );
  }
}