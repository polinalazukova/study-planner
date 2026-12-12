import 'package:flutter/material.dart';
import 'services/task_repository.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = TaskRepository();
  await repository.init();

  runApp(StudyPlannerApp(repository: repository));
}

class StudyPlannerApp extends StatelessWidget {
  final TaskRepository repository;
  const StudyPlannerApp({Key? key, required this.repository}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Планировщик',
      theme: ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color.fromARGB(255, 123, 124, 131),
  ),
),
      home: HomeScreen(repository: repository),
    );
  }
}
