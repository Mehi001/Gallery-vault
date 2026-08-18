import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'app_database.dart';

enum QueueStatus { trash, upload, synced }

class QueueItem {
  final String id;
  final String path;
  final String hash;
  final QueueStatus status;
  final String albumTag;
  final DateTime addedAt;

  QueueItem({
    required this.id,
    required this.path,
    required this.hash,
    required this.status,
    this.albumTag = 'default',
    required this.addedAt,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'path': path,
        'hash': hash,
        'status': status.name,
        'album_tag': albumTag,
        'added_at': addedAt.millisecondsSinceEpoch,
      };

  static QueueItem fromJson(Map<String, Object?> json) => QueueItem(
        id: json['id'] as String,
        path: json['path'] as String,
        hash: json['hash'] as String,
        status: QueueStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => QueueStatus.upload,
        ),
        albumTag: (json['album_tag'] as String?) ?? 'default',
        addedAt: DateTime.fromMillisecondsSinceEpoch(json['added_at'] as int),
      );
}

class QueueRepository {
  final AppDatabase _appDb = AppDatabase.instance;

  Future<void> addItem(QueueItem item) async {
    final db = await _appDb.database;
    await db.insert(
      'queue_items',
      item.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<QueueItem>> getItemsByStatus(QueueStatus status) async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      where: 'status = ?',
      whereArgs: [status.name],
      orderBy: 'added_at DESC',
    );
    return maps.map((json) => QueueItem.fromJson(json)).toList();
  }

  Future<List<QueueItem>> getAllVaultAndQueueItems() async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      where: 'status = ? OR status = ?',
      whereArgs: [QueueStatus.upload.name, QueueStatus.synced.name],
      orderBy: 'added_at DESC',
    );
    return maps.map((json) => QueueItem.fromJson(json)).toList();
  }

  Future<void> markAsSynced(String id) async {
    final db = await _appDb.database;
    await db.update(
      'queue_items',
      {'status': QueueStatus.synced.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markHashAsSynced(String hash) async {
    final db = await _appDb.database;
    await db.update(
      'queue_items',
      {'status': QueueStatus.synced.name},
      where: 'hash = ?',
      whereArgs: [hash],
    );
  }

  Future<QueueItem?> getItem(String id) async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return QueueItem.fromJson(maps.first);
  }

  Future<QueueItem?> popLastItem() async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      orderBy: 'added_at DESC',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    final item = QueueItem.fromJson(maps.first);
    await removeItem(item.id);
    return item;
  }

  Future<int> getCountByStatus(QueueStatus status) async {
    final db = await _appDb.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM queue_items WHERE status = ?',
      [status.name],
    );
    if (result.isNotEmpty && result.first['count'] != null) {
      return result.first['count'] as int;
    }
    return 0;
  }

  Future<void> removeItem(String id) async {
    final db = await _appDb.database;
    await db.delete(
      'queue_items',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> clearStatus(QueueStatus status) async {
    final db = await _appDb.database;
    await db.delete(
      'queue_items',
      where: 'status = ?',
      whereArgs: [status.name],
    );
  }
}

final queueRepositoryProvider = Provider<QueueRepository>((ref) {
  return QueueRepository();
});
