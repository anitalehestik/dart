import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'local_database_service.dart';

class FirestoreService {
  final CollectionReference _tasks =
  FirebaseFirestore.instance.collection('tasks');
  final CollectionReference _history =
  FirebaseFirestore.instance.collection('history');
  final CollectionReference _notes =
  FirebaseFirestore.instance.collection('notes');

  final LocalDatabaseService _localDb = LocalDatabaseService();

  /// === Задачи ===

  /// Стрим всех задач из SQLite
  Stream<List<Map<String, dynamic>>> getTasks() => _localDb.watchTasks();

  /// Стрим только сегодняшних задач
  Stream<List<Map<String, dynamic>>> getTodayTasks() {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return _localDb.watchTasks().map((tasks) {
      return tasks.where((task) {
        final createdAt = task['createdAt'] != null
            ? DateTime.tryParse(task['createdAt']) ?? today
            : today;
        return createdAt.isAfter(startOfDay) && createdAt.isBefore(endOfDay);
      }).toList();
    });
  }

  /// Добавить задачу
  Future<void> addTask(String title) async {
    final localId = await _localDb.insertTask(title);
    _uploadTaskToFirestore(localId, title);
  }

  /// Фоновая загрузка задачи в Firestore
  Future<void> _uploadTaskToFirestore(int localId, String title) async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none) {
      final query =
      await _tasks.where('localId', isEqualTo: localId).get();
      if (query.docs.isEmpty) {
        await _tasks.add({
          'title': title,
          'done': false,
          'createdAt': Timestamp.now(),
          'localId': localId,
        });
      }
    }
  }

  /// Переключить статус задачи (и архивировать, если выполнена)
  Future<void> toggleTask(int localId, bool currentValue) async {
    await _localDb.updateTask(localId, !currentValue);

    if (!currentValue) {
      final tasks = await _localDb.getTasks();
      final task = tasks.firstWhere(
            (e) => e['id'] == localId,
        orElse: () => {},
      );
      if (task.isNotEmpty) {
        await _localDb.archiveTask(localId);
      }
    }

    _toggleTaskFirestore(localId, currentValue);
  }

  /// Синхронное обновление в Firestore
  Future<void> _toggleTaskFirestore(int localId, bool currentValue) async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none) {
      final query =
      await _tasks.where('localId', isEqualTo: localId).get();
      if (query.docs.isNotEmpty) {
        final doc = query.docs.first;
        if (!currentValue) {
          await _history.add({
            'title': doc['title'],
            'done': true,
            'createdAt': doc['createdAt'],
            'completedAt': Timestamp.now(),
          });
          await doc.reference.delete();
        } else {
          await doc.reference.update({'done': !currentValue});
        }
      }
    }
  }

  /// Удалить задачу локально и из Firestore
  Future<void> deleteTask(int localId) async {
    await _localDb.deleteTask(localId);

    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none) {
      final query =
      await _tasks.where('localId', isEqualTo: localId).get();
      for (var doc in query.docs) {
        await doc.reference.delete();
      }
    }
  }

  /// Удалить задачу с записью в историю
  Future<void> deleteTaskWithHistory(int localId) async {
    final tasks = await _localDb.getTasks();
    final task = tasks.firstWhere(
          (e) => e['id'] == localId,
      orElse: () => {},
    );

    await _localDb.deleteTask(localId);

    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none && task.isNotEmpty) {
      await _history.add({
        'title': '[Удалена] ${task['title']}',
        'done': false,
        'createdAt': Timestamp.now(),
        'completedAt': Timestamp.now(),
      });

      final query =
      await _tasks.where('localId', isEqualTo: localId).get();
      for (var doc in query.docs) {
        await doc.reference.delete();
      }
    }
  }

  /// Синхронизация: задачи и архив
  Future<void> syncWithFirestore() async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none) {
      // Задачи
      final localTasks = await _localDb.getTasks();
      for (var task in localTasks) {
        final localId = task['id'];
        final query =
        await _tasks.where('localId', isEqualTo: localId).get();
        if (query.docs.isEmpty) {
          await _tasks.add({
            'title': task['title'],
            'done': task['done'] == 1,
            'createdAt': Timestamp.now(),
            'localId': localId,
          });
        }
      }

      // Архив
      final archivedTasks = await _localDb.getArchivedTasks();
      for (var task in archivedTasks) {
        final exists = await _history
            .where('title', isEqualTo: task['title'])
            .get();
        if (exists.docs.isEmpty) {
          await _history.add({
            'title': task['title'],
            'done': true,
            'createdAt': Timestamp.now(),
            'completedAt': Timestamp.fromDate(
              DateTime.tryParse(task['completedAt'] ?? '') ?? DateTime.now(),
            ),
          });
        }
      }
    }
  }

  /// === История ===

  /// Онлайн история из Firestore
  Stream<List<Map<String, dynamic>>> getCompletedTasks() {
    return _history
        .orderBy('completedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
      return {
        'id': doc.id,
        'title': doc['title'],
        'completedAt': doc['completedAt'],
      };
    }).toList());
  }

  /// Офлайн история из SQLite
  Stream<List<Map<String, dynamic>>> watchLocalArchivedTasks() {
    return _localDb.watchArchivedTasks();
  }

  /// === Заметки ===

  Stream<List<Map<String, dynamic>>> getNotes() => _localDb.watchNotes();

  Future<void> addNote(String text) async {
    final localId = await _localDb.insertNote(text);
    _uploadNoteToFirestore(localId, text);
  }

  Future<void> _uploadNoteToFirestore(int localId, String text) async {
    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none) {
      final query =
      await _notes.where('localId', isEqualTo: localId).get();
      if (query.docs.isEmpty) {
        await _notes.add({
          'text': text,
          'createdAt': Timestamp.now(),
          'localId': localId,
        });
      }
    }
  }

  Future<void> deleteNote(int localId) async {
    await _localDb.deleteNote(localId);

    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity != ConnectivityResult.none) {
      final query =
      await _notes.where('localId', isEqualTo: localId).get();
      for (var doc in query.docs) {
        await doc.reference.delete();
      }
    }
  }
}
