import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';

class MediaCache {
  static final MediaCache instance = MediaCache._internal();
  MediaCache._internal();

  final Map<String, Uint8List> _cache = {};
  final Set<String> _loading = {};
  static const int maxCacheSize = 80;

  Uint8List? get(String id) => _cache[id];

  bool contains(String id) => _cache.containsKey(id);

  Future<Uint8List?> loadThumbnail(AssetEntity entity, {ThumbnailSize size = const ThumbnailSize(720, 1280), int quality = 85}) async {
    if (_cache.containsKey(entity.id)) {
      return _cache[entity.id];
    }

    if (_loading.contains(entity.id)) {
      // Artıq yüklənmə prosesindədirsə bir qədər gözlə
      int retries = 0;
      while (_loading.contains(entity.id) && retries < 20) {
        await Future.delayed(const Duration(milliseconds: 30));
        if (_cache.containsKey(entity.id)) return _cache[entity.id];
        retries++;
      }
    }

    _loading.add(entity.id);
    try {
      final bytes = await entity.thumbnailDataWithSize(size, quality: quality);
      if (bytes != null) {
        if (_cache.length >= maxCacheSize) {
          // Ən köhnə keş elementini sil
          _cache.remove(_cache.keys.first);
        }
        _cache[entity.id] = bytes;
      }
      return bytes;
    } catch (_) {
      return null;
    } finally {
      _loading.remove(entity.id);
    }
  }

  void prefetch(List<AssetEntity> entities, {int count = 5}) {
    final toFetch = entities.take(count);
    for (final entity in toFetch) {
      if (!_cache.containsKey(entity.id) && !_loading.contains(entity.id)) {
        loadThumbnail(entity);
      }
    }
  }

  void clear() {
    _cache.clear();
    _loading.clear();
  }
}
