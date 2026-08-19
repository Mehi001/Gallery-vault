import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../../core/api/api_client.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/utils/media_cache.dart';

class VaultThumbnailWidget extends ConsumerStatefulWidget {
  final QueueItem item;
  final BoxFit fit;

  const VaultThumbnailWidget({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
  });

  @override
  ConsumerState<VaultThumbnailWidget> createState() => _VaultThumbnailWidgetState();
}

class _VaultThumbnailWidgetState extends ConsumerState<VaultThumbnailWidget> {
  Uint8List? _cachedThumbnail;
  bool _isLocalFileAvailable = false;
  bool _isLoading = true;
  bool _isVideo = false;

  @override
  void initState() {
    super.initState();
    _loadAdaptiveThumbnail();
  }

  @override
  void didUpdateWidget(covariant VaultThumbnailWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id || oldWidget.item.path != widget.item.path) {
      _loadAdaptiveThumbnail();
    }
  }

  Future<void> _loadAdaptiveThumbnail() async {
    final item = widget.item;
    final file = File(item.path);

    // 1. Fayl uzantısına görə video olub-olmadığını təyin et
    final lowerPath = item.path.toLowerCase();
    _isVideo = lowerPath.endsWith('.mp4') ||
        lowerPath.endsWith('.mov') ||
        lowerPath.endsWith('.mkv') ||
        lowerPath.endsWith('.avi') ||
        lowerPath.endsWith('.3gp');

    // 2. Yaddaş keşində artıq thumbnail varsa
    final cached = MediaCache.instance.get(item.id);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _cachedThumbnail = cached;
          _isLocalFileAvailable = file.existsSync();
          _isLoading = false;
        });
      }
      return;
    }

    // 3. Yoxla: Fayl telefonda mövcuddurmu?
    if (file.existsSync()) {
      _isLocalFileAvailable = true;

      // Əgər videodursa və ya kiçik şəkil thumbnail lazımdırsa
      try {
        final entity = await AssetEntity.fromId(item.id);
        if (entity != null) {
          final thumb = await MediaCache.instance.loadThumbnail(
            entity,
            size: const ThumbnailSize(250, 250),
            quality: 75,
          );
          if (mounted && thumb != null) {
            setState(() {
              _cachedThumbnail = thumb;
              _isLoading = false;
            });
            return;
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    // 4. Əgər birbaşa keş faylı silinibdirsə, lakin Entity qalırsa
    if (!item.id.startsWith('srv_')) {
      try {
        final entity = await AssetEntity.fromId(item.id);
        if (entity != null) {
          final thumb = await MediaCache.instance.loadThumbnail(
            entity,
            size: const ThumbnailSize(250, 250),
            quality: 75,
          );
          if (mounted && thumb != null) {
            setState(() {
              _cachedThumbnail = thumb;
              _isLocalFileAvailable = true;
              _isLoading = false;
            });
            return;
          }
        }
      } catch (_) {}
    }

    _isLocalFileAvailable = false;
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = File(widget.item.path);

    // A) Yaddaş keşindən thumbnail (Video və ya Şəkil)
    if (_cachedThumbnail != null) {
      return Image.memory(
        _cachedThumbnail!,
        fit: widget.fit,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
      );
    }

    // B) Şəkil üçün yerli fayldan oxu
    if (_isLocalFileAvailable && !_isVideo && file.existsSync()) {
      return Image.file(
        file,
        fit: widget.fit,
        cacheWidth: 250,
        cacheHeight: 250,
        errorBuilder: (_, __, ___) => _buildFallbackIcon(),
      );
    }

    // C) Əgər yalnız serverdədirsə, server miniatürünü yüklə
    if (!_isLocalFileAvailable && widget.item.serverId != null) {
      final settings = ref.watch(settingsNotifierProvider);
      final thumbUrl = '${settings.serverUrl}/api/v1/vault/files/${widget.item.serverId}/thumbnail';

      return Image.network(
        thumbUrl,
        fit: widget.fit,
        headers: {'X-Auth-Token': settings.authToken},
        errorBuilder: (_, __, ___) => _buildFallbackIcon(),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: Colors.grey.shade900,
            child: const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.lightBlueAccent),
              ),
            ),
          );
        },
      );
    }

    // D) Yüklənir
    if (_isLoading) {
      return Container(
        color: Colors.grey.shade900,
        child: const Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white38),
          ),
        ),
      );
    }

    return _buildFallbackIcon();
  }

  Widget _buildFallbackIcon() {
    return Container(
      color: Colors.grey.shade900,
      child: Center(
        child: Icon(
          _isVideo ? Icons.videocam_rounded : Icons.photo_library_outlined,
          size: 26,
          color: Colors.white38,
        ),
      ),
    );
  }
}
