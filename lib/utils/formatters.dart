// Форматирует DateTime в строку формата "ЧЧ:ММ"
String formatTime(DateTime time) {
  return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
}

// Форматирует количество минут в читаемый вид
String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return h > 0 ? '$h ч $m мин' : '$m мин';
}
