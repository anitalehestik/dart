import 'package:flutter/material.dart';
import '../Services/firestore_service.dart';
import '../Services/weather_service.dart';
import 'settings_screen.dart';
import 'history_screen.dart';
import 'add_task_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final WeatherService _weatherService = WeatherService();

  Map<String, dynamic>? _weather;
  Set<int> _animatingTasks = {};

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  void _loadWeather() async {
    try {
      final data = await _weatherService.fetchTallinnWeather();
      setState(() {
        _weather = data;
      });
    } catch (e) {
      print('Ошибка загрузки погоды: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Главная'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Сегодня, ${now.day}.${now.month}.${now.year}',
                style: TextStyle(fontSize: 18, color: Colors.grey[700]),
              ),
              const SizedBox(height: 10),

              /// === Погода ===
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.blue[50],
                ),
                padding: const EdgeInsets.all(16),
                child: _weather == null
                    ? const Center(child: CircularProgressIndicator())
                    : Row(
                  children: [
                    Image.network(
                      'https://openweathermap.org/img/wn/${_weather!['icon']}@2x.png',
                      width: 64,
                      height: 64,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _weather!['city'],
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_weather!['temp']}°C, ощущается как ${_weather!['feels_like']}°C',
                            style: const TextStyle(fontSize: 16),
                          ),
                          Text(
                            _weather!['description'],
                            style: TextStyle(color: Colors.grey[700]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'Сегодняшние задачи',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              /// === Список задач ===
              Expanded(
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _firestoreService.getTasks(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final now = DateTime.now();
                    final startOfDay = DateTime(now.year, now.month, now.day);
                    final endOfDay = startOfDay.add(const Duration(days: 1));

                    final tasks = (snapshot.data ?? []).where((task) {
                      if (task['createdAt'] != null) {
                        final createdAt = DateTime.tryParse(task['createdAt']);
                        if (createdAt != null) {
                          return createdAt.isAfter(startOfDay) &&
                              createdAt.isBefore(endOfDay);
                        }
                      }
                      return true;
                    }).toList();

                    if (tasks.isEmpty) {
                      return const Center(child: Text('Нет задач на сегодня'));
                    }

                    return ListView.builder(
                      itemCount: tasks.length,
                      itemBuilder: (context, index) {
                        final task = tasks[index];
                        final taskId = task['id'] as int;

                        return AnimatedOpacity(
                          duration: const Duration(milliseconds: 300),
                          opacity: _animatingTasks.contains(taskId) ? 0.0 : 1.0,
                          onEnd: () =>
                              setState(() => _animatingTasks.remove(taskId)),
                          child: Card(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: ListTile(
                              title: Text(task['title']),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  /// ✅ Кнопка Done
                                  ElevatedButton(
                                    onPressed: () {
                                      setState(() => _animatingTasks.add(taskId));

                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Задача выполнена!'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );

                                      Future.delayed(const Duration(milliseconds: 400))
                                          .then((_) {
                                        _firestoreService.toggleTask(taskId, false);
                                      });
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Done'),
                                  ),
                                  const SizedBox(width: 8),

                                  /// ✅ Новая кнопка Delete
                                  ElevatedButton(
                                    onPressed: () {
                                      setState(() => _animatingTasks.add(taskId));

                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Задача удалена!'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );

                                      Future.delayed(const Duration(milliseconds: 400))
                                          .then((_) {
                                        _firestoreService.deleteTaskWithHistory(taskId);
                                      });
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddTaskScreen()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
