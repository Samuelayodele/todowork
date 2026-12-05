import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/task.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter('hive_box');
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Daily Planner',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const StartupGate(
        onboardingScreen: OnboardingScreen(),
        todoHomeScreen: TaskPage(),
      ),
    );
  }
}

/// Saves the onboarding completion flag and navigates to the home screen
Future<void> completeOnboarding(BuildContext context, Widget homeScreen) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('seenOnboarding', true);

  if (!context.mounted) return;
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => homeScreen),
  );
}

/// Checks SharedPreferences on startup to decide which screen to show
class StartupGate extends StatefulWidget {
  final Widget onboardingScreen;
  final Widget todoHomeScreen;

  const StartupGate({
    super.key,
    required this.onboardingScreen,
    required this.todoHomeScreen,
  });

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late final Future<bool> _seenOnboardingFuture;

  @override
  void initState() {
    super.initState();
    _seenOnboardingFuture = _loadSeenOnboarding();
  }

  Future<bool> _loadSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('seenOnboarding') ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _seenOnboardingFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return snapshot.data == true
            ? widget.todoHomeScreen
            : widget.onboardingScreen;
      },
    );
  }
}

/// Intro / Onboarding Screen with Skip button
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.check_circle_outline, size: 100, color: Colors.blue),
              const SizedBox(height: 24),
              const Text(
                'Welcome to Daily Planner',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Organize your daily tasks offline with fast local storage.',
                style: TextStyle(fontSize: 16, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => completeOnboarding(context, const TaskPage()),
                  child: const Text('Skip / Get Started'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Main Hive To-Do Screen
class TaskPage extends StatefulWidget {
  const TaskPage({super.key});

  @override
  State<TaskPage> createState() => _TaskPageState();
}

class _TaskPageState extends State<TaskPage> {
  String? _newTaskContent;
  Box? _box;

  Future<void> _resetOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('seenOnboarding');

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const OnboardingScreen()),
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final deviceHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: deviceHeight * 0.1,
        title: const Text(
          'Daily Planner',
          style: TextStyle(fontSize: 24),
        ),
        actions: [
          IconButton(
            tooltip: 'Reset Intro Screen',
            icon: const Icon(Icons.refresh),
            onPressed: _resetOnboarding,
          ),
        ],
      ),
      body: _tasksView(),
      floatingActionButton: FloatingActionButton(
        onPressed: _displayTaskPopup,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _tasksView() {
    return FutureBuilder(
      future: Hive.openBox('tasks'),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _box = snapshot.data;
          return _todoList();
        } else {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }
      },
    );
  }

  Widget _todoList() {
    final List tasks = _box!.values.toList();

    if (tasks.isEmpty) {
      return const Center(
        child: Text(
          'No tasks yet. Tap + to add one!',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = Task.fromMap(tasks[index]);

        return ListTile(
          title: Text(
            task.toDo,
            style: TextStyle(
              decoration: task.done ? TextDecoration.lineThrough : null,
            ),
          ),
          subtitle: Text(_formatDate(task.timestamp)),
          trailing: Icon(
            task.done
                ? Icons.check_box_outlined
                : Icons.check_box_outline_blank,
            color: task.done ? Colors.green : null,
          ),
          onTap: () {
            task.done = !task.done;
            _box!.putAt(index, task.toMap());
            setState(() {});
          },
          onLongPress: () => _confirmDelete(index, task.toDo),
        );
      },
    );
  }

  void _displayTaskPopup() {
    _newTaskContent = null;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Add a To-Do'),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Enter task...'),
            onChanged: (value) {
              _newTaskContent = value;
            },
            onSubmitted: (_) => _saveTask(dialogContext),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => _saveTask(dialogContext),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  void _saveTask(BuildContext dialogContext) {
    if (_newTaskContent != null && _newTaskContent!.trim().isNotEmpty) {
      final task = Task(
        toDo: _newTaskContent!.trim(),
        timestamp: DateTime.now(),
        done: false,
      );
      _box!.add(task.toMap());
      setState(() {});
    }
    Navigator.pop(dialogContext);
  }

  void _confirmDelete(int index, String taskName) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete Task?'),
          content: Text('Remove "$taskName" from your list?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                _box!.deleteAt(index);
                setState(() {});
                Navigator.pop(dialogContext);
              },
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }
}