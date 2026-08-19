import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart' as import_pm;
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
  final int? serverId;

  QueueItem({
    required this.id,
    required this.path,
    required this.hash,
    required this.status,
    this.albumTag = 'default',
    required this.addedAt,
    this.serverId,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'path': path,
        'hash': hash,
        'status': status.name,
        'album_tag': albumTag,
        'added_at': addedAt.millisecondsSinceEpoch,
        if (serverId != null) 'server_id': serverId,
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
        serverId: json['server_id'] as int?,
      );

  QueueItem copyWith({
    String? id,
    String? path,
    String? hash,
    QueueStatus? status,
    String? albumTag,
    DateTime? addedAt,
    int? serverId,
  }) {
    return QueueItem(
      id: id ?? this.id,
      path: path ?? this.path,
      hash: hash ?? this.hash,
      status: status ?? this.status,
      albumTag: albumTag ?? this.albumTag,
      addedAt: addedAt ?? this.addedAt,
      serverId: serverId ?? this.serverId,
    );
  }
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

  Future<Set<String>> getAllSwipedIds() async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      columns: ['id'],
    );
    return maps.map((json) => json['id'] as String).toSet();
  }

  Future<Set<String>> getAllSyncedHashes() async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      columns: ['hash'],
      where: 'status = ?',
      whereArgs: [QueueStatus.synced.name],
    );
    return maps.map((json) => json['hash'] as String).toSet();
  }

  Future<void> markAsSynced(String id, {int? serverId}) async {
    final db = await _appDb.database;
    final values = <String, Object?>{
      'status': QueueStatus.synced.name,
    };
    if (serverId != null) values['server_id'] = serverId;

    await db.update(
      'queue_items',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markHashAsSynced(String hash, {int? serverId}) async {
    final db = await _appDb.database;
    final values = <String, Object?>{
      'status': QueueStatus.synced.name,
    };
    if (serverId != null) values['server_id'] = serverId;

    await db.update(
      'queue_items',
      values,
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

  Future<QueueItem?> getItemByHash(String hash) async {
    final db = await _appDb.database;
    final maps = await db.query(
      'queue_items',
      where: 'hash = ?',
      whereArgs: [hash],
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

  Future<void> removeItemByHash(String hash) async {
    final db = await _appDb.database;
    await db.delete(
      'queue_items',
      where: 'hash = ?',
      whereArgs: [hash],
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

  /// Serverdən gələn bütün arxivləşdirilmiş faylları lokal bazaya sinxronlaşdırır
  Future<int> syncServerFiles(List<Map<String, dynamic>> serverFiles) async {
    final db = await _appDb.database;
    int addedCount = 0;

    await db.transaction((txn) async {
      for (final raw in serverFiles) {
        final serverId = raw['id'] as int?;
        final fileHash = (raw['file_hash'] as String?) ?? '';
        final originalFilename = (raw['original_filename'] as String?) ?? 'file_$serverId';
        final albumTag = (raw['album_tag'] as String?) ?? 'default';
        final createdAtStr = raw['created_at'] as String?;
        final addedAt = createdAtStr != null
            ? DateTime.tryParse(createdAtStr) ?? DateTime.now()
            : DateTime.now();

        if (fileHash.isEmpty) continue;

        // Mövcud olub-olmadığını yoxlayırıq
        final existing = await txn.query(
          'queue_items',
          where: 'hash = ?',
          whereArgs: [fileHash],
          limit: 1,
        );

        if (existing.isNotEmpty) {
          // Statusu synced edirik və server_id-ni yazırıq
          await txn.update(
            'queue_items',
            {
              'status': QueueStatus.synced.name,
              if (serverId != null) 'server_id': serverId,
            },
            where: 'hash = ?',
            whereArgs: [fileHash],
          );
        } else {
          // Yeni server qeydi kimi əlavə edirik
          await txn.insert(
            'queue_items',
            {
              'id': 'srv_${serverId ?? fileHash.substring(0, 8)}',
              'path': originalFilename,
              'hash': fileHash,
              'status': QueueStatus.synced.name,
              'album_tag': albumTag,
              'added_at': addedAt.millisecondsSinceEpoch,
              if (serverId != null) 'server_id': serverId,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          addedCount++;
        }
      }
    });

    return addedCount;
  }

  /// Verilmiş gündən (məs: 45 gün) daha əvvəl yedəklənmiş və hələ də telefonda olan faylları gətirir
  Future<List<QueueItem>> getOldSyncedItemsStillOnDevice({int days = 45}) async {
    final db = await _appDb.database;
    final cutoff = DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;

    final maps = await db.query(
      'queue_items',
      where: 'status = ? AND added_at <= ?',
      whereArgs: [QueueStatus.synced.name, cutoff],
      orderBy: 'added_at ASC',
    );

    final allOldSynced = maps.map((json) => QueueItem.fromJson(json)).toList();
    final List<QueueItem> onDevice = [];

    for (final item in allOldSynced) {
      final file = File(item.path);
      if (file.existsSync()) {
        onDevice.add(item);
      }
    }

    return onDevice;
  }

  /// Seçilmiş faylları yalnız cihazın daxili yaddaşından və qalereyasından silir (Server nüsxəsi toxunulmaz qalır)
  Future<int> deleteItemsFromDeviceOnly(List<QueueItem> items) async {
    if (items.isEmpty) return 0;
    final db = await _appDb.database;
    final assetIdsToDelete = <String>[];
    int deletedCount = 0;

    for (final item in items) {
      // 1. Fiziki faylı diskdən sil
      final file = File(item.path);
      if (file.existsSync()) {
        try {
          await file.delete();
          deletedCount++;
        } catch (_) {}
      }

      // 2. PhotoManager qalereya id-sini yığ
      if (!item.id.startsWith('srv_')) {
        assetIdsToDelete.add(item.id);
      }

      // 3. Verilənlər bazasında lokal yol əvəzinə server qeydi formatına çevir
      final filename = item.path.split('/').last;
      await db.update(
        'queue_items',
        {
          'path': filename,
        },
        where: 'id = ?',
        whereArgs: [item.id],
      );
    }

    if (assetIdsToDelete.isNotEmpty) {
      try {
        await import_pm.PhotoManager.editor.deleteWithIds(assetIdsToDelete);
      } catch (_) {}
    }

    return deletedCount;
  }
}

final queueRepositoryProvider = Provider<QueueRepository>((ref) {
  return QueueRepository();
});
