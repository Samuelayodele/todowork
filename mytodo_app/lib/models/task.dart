class Task {
  String toDo;
  DateTime timestamp;
  bool done;

  Task({
    required this.toDo,
    required this.timestamp,
    required this.done,
  });

  Map<String, dynamic> toMap() {
    return {
      'toDo': toDo,
      'timestamp': timestamp,
      'done': done,
    };
  }

  factory Task.fromMap(Map<dynamic, dynamic> task) {
    return Task(
      toDo: task['toDo'],
      timestamp: task['timestamp'],
      done: task['done'],
    );
  }
}