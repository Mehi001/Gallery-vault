import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('gallery_vault.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _createDB(Database db, int version) async {
    const idType = 'TEXT PRIMARY KEY';
    const textType = 'TEXT NOT NULL';
    const integerType = 'INTEGER NOT NULL';

    await db.execute('''
CREATE TABLE queue_items (
  id $idType,
  path $textType,
  hash $textType,
  status $textType,
  album_tag TEXT DEFAULT 'default',
  added_at $integerType,
  server_id INTEGER
)
''');
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute("ALTER TABLE queue_items ADD COLUMN album_tag TEXT DEFAULT 'default'");
    }
    if (oldVersion < 3) {
      await db.execute("ALTER TABLE queue_items ADD COLUMN server_id INTEGER");
    }
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}
