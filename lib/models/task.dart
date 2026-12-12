import 'package:flutter/material.dart';

enum Difficulty { easy, medium, hard }

class Task {
  String id;
  String title;
  String? comment;
  DateTime deadline;
  DateTime? timeSlot;
  bool isFlexible;
  bool isCompleted;
  int plannedMinutes;
  int? actualMinutes;
  Difficulty difficulty;
  String? topic;
  String? kind;
  int? predictedMinutes;
  String? place;

  Task({
    required this.id,
    required this.title,
    this.comment,
    required this.deadline,
    this.timeSlot,
    this.isFlexible = true,
    this.isCompleted = false,
    this.plannedMinutes = 30,
    this.actualMinutes,
    this.topic,
    this.kind,
    this.predictedMinutes,
    this.place,
    this.difficulty = Difficulty.medium,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'topic': topic,
      'kind': kind,
      'predictedMinutes': predictedMinutes,
      'place': place,
      'comment': comment,
      'deadline': deadline.toIso8601String(),
      'timeSlot': timeSlot?.toIso8601String(),
      'isFlexible': isFlexible,
      'isCompleted': isCompleted,
      'plannedMinutes': plannedMinutes,
      'actualMinutes': actualMinutes,
      'difficulty': difficulty.index,
    };
  }

  factory Task.fromMap(Map<dynamic, dynamic> map) {
    return Task(
      id: map['id'] as String,
      title: map['title'] as String,
      topic: map['topic'] as String?,
      kind: map['kind'] as String?,
      predictedMinutes: map['predictedMinutes'] as int?,
      place: map['place'] as String?,
      comment: map['comment'] as String?,
      deadline: DateTime.parse(map['deadline'] as String),
      timeSlot: map['timeSlot'] != null
          ? DateTime.parse(map['timeSlot'] as String)
          : null,
      isFlexible: map['isFlexible'] as bool? ?? true,
      isCompleted: map['isCompleted'] as bool,
      plannedMinutes: map['plannedMinutes'] as int? ?? 30,
      actualMinutes: map['actualMinutes'] as int?,
      difficulty: Difficulty.values[map['difficulty'] as int? ?? 1],
    );
  }
}

// Extension для красивого отображения сложности
extension DifficultyExtension on Difficulty {
  IconData get icon {
    switch (this) {
      case Difficulty.easy:
        return Icons.sentiment_satisfied;
      case Difficulty.medium:
        return Icons.sentiment_neutral;
      case Difficulty.hard:
        return Icons.sentiment_very_dissatisfied;
    }
  }

  Color get color {
    switch (this) {
      case Difficulty.easy:
        return Colors.green;
      case Difficulty.medium:
        return Colors.orange;
      case Difficulty.hard:
        return Colors.red;
    }
  }

  String get text {
    switch (this) {
      case Difficulty.easy:
        return 'Легко';
      case Difficulty.medium:
        return 'Средне';
      case Difficulty.hard:
        return 'Сложно';
    }
  }
}
