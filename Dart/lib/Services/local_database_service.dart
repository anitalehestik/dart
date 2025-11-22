import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class LocalDatabaseService {
  static final LocalDatabaseService _instance = LocalDatabaseService._internal();
  factory LocalDatabaseService() => _instance;

  LocalDatabaseService._internal();

  Database? _db;

  final StreamController<List<Map<String, dynamic>>> _tasksController =
  StreamController<List<Map<String, dynamic>>>.broadcast();
  final StreamController<List<Map<String, dynamic>>> _notesController =
  StreamController<List<Map<String, dynamic>>>.broadcast();
  final StreamController<List<Map<String, dynamic>>> _archivedTasksController =
  StreamController<List<Map<String, dynamic>>>.broadcast();

  /// === Инициализация ===
  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final path = join(await getDatabasesPath(), 'tasks.db');
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT,
            done INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE archived_tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT,
            completedAt TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE notes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            text TEXT,
            createdAt TEXT
          )
        ''');
      },
    );
    _notifyTasks();
    _notifyNotes();
    _notifyArchivedTasks();
    return db;
  }

  /// === Streams ===
  Stream<List<Map<String, dynamic>>> watchTasks() => _tasksController.stream;
  Stream<List<Map<String, dynamic>>> watchNotes() => _notesController.stream;
  Stream<List<Map<String, dynamic>>> watchArchivedTasks() =>
      _archivedTasksController.stream;

  Future<void> _notifyTasks() async {
    final db = await database;
    final tasks = await db.query('tasks');
    _tasksController.add(tasks);
  }

  Future<void> _notifyNotes() async {
    final db = await database;
    final notes = await db.query('notes');
    _notesController.add(notes);
  }

  Future<void> _notifyArchivedTasks() async {
    final db = await database;
    final archived = await db.query('archived_tasks', orderBy: 'completedAt DESC');
    _archivedTasksController.add(archived);
  }

  /// === CRUD Задачи ===
  Future<int> insertTask(String title) async {
    final db = await database;
    final id = await db.insert('tasks', {'title': title, 'done': 0});
    await _notifyTasks();
    return id;
  }

  Future<void> updateTask(int id, bool done) async {
    final db = await database;
    await db.update(
      'tasks',
      {'done': done ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await _notifyTasks();
  }

  Future<void> deleteTask(int id) async {
    final db = await database;
    await db.delete('tasks', where: 'id = ?', whereArgs: [id]);
    await _notifyTasks();
  }

  /// === Завершить задачу и перенести в архив ===
  Future<void> archiveTask(int id) async {
    final db = await database;
    final tasks = await db.query('tasks', where: 'id = ?', whereArgs: [id]);
    if (tasks.isNotEmpty) {
      final title = tasks.first['title'];
      await db.insert('archived_tasks', {
        'title': title,
        'completedAt': DateTime.now().toIso8601String(),
      });
      await db.delete('tasks', where: 'id = ?', whereArgs: [id]);
      await _notifyTasks();
      await _notifyArchivedTasks();
    }
  }

  Future<List<Map<String, dynamic>>> getTasks() async {
    final db = await database;
    return await db.query('tasks');
  }

  Future<bool> existsTask(int id) async {
    final db = await database;
    final res = await db.query('tasks', where: 'id = ?', whereArgs: [id]);
    return res.isNotEmpty;
  }

  /// === Архив ===
  Future<List<Map<String, dynamic>>> getArchivedTasks() async {
    final db = await database;
    return await db.query('archived_tasks', orderBy: 'completedAt DESC');
  }

  /// === Notes ===
  Future<int> insertNote(String text) async {
    final db = await database;
    final id = await db.insert('notes', {
      'text': text,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _notifyNotes();
    return id;
  }

  Future<List<Map<String, dynamic>>> getNotes() async {
    final db = await database;
    return await db.query('notes', orderBy: 'createdAt DESC');
  }

  Future<void> deleteNote(int id) async {
    final db = await database;
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
    await _notifyNotes();
  }

  /// === Освобождение ресурсов ===
  void dispose() {
    _tasksController.close();
    _notesController.close();
    _archivedTasksController.close();
  }
}
