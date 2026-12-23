import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'tables/db_tables.dart';

typedef DatabaseMigration = Future<void> Function(Database db);

class AppDatabase {
  AppDatabase({
    DatabaseFactory? factory,
    String? customPath,
  })  : _factory = factory ?? databaseFactory,
        _customPath = customPath;

  static const String databaseName = 'vehicle_inspection.db';
  static const int schemaVersion = 1;

  /// Registro ordenado de migraciones por version destino (ej. 2: migrarDe1A2).
  static final Map<int, DatabaseMigration> _migrations = {};

  final DatabaseFactory _factory;
  final String? _customPath;
  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final dbPath = _customPath ?? p.join(await _factory.getDatabasesPath(), databaseName);
    return _factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    for (final statement in DbTables.createStatementsV1) {
      batch.execute(statement);
    }
    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    for (var nextVersion = oldVersion + 1; nextVersion <= newVersion; nextVersion++) {
      final migration = _migrations[nextVersion];
      if (migration != null) {
        await migration(db);
      }
    }
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }
}
