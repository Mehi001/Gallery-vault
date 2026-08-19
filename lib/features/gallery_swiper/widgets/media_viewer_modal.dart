import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';
import '../../../core/api/api_client.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/services/upload_service.dart';
import '../controllers/swiper_controller.dart';
import '../models/photo_item.dart';

class MediaViewerModal extends ConsumerStatefulWidget {
  final PhotoItem? photo;
  final QueueItem? queueItem;
  final String? directPath;

  const MediaViewerModal({
    super.key,
    this.photo,
    this.queueItem,
    this.directPath,
  });

  static void show(BuildContext context, PhotoItem photo) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: 0.94),
        pageBuilder: (context, _, __) => MediaViewerModal(photo: photo),
      ),
    );
  }

  static void showFromQueueItem(BuildContext context, QueueItem item) {
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: true,
        barrierColor: Colors.black.withValues(alpha: 0.94),
        pageBuilder: (context, _, __) => MediaViewerModal(queueItem: item),
      ),
    );
  }

  @override
  ConsumerState<MediaViewerModal> createState() => _MediaViewerModalState();
}

class _MediaViewerModalState extends ConsumerState<MediaViewerModal> {
  File? _file;
  String? _remoteUrl;
  bool _isLoading = true;
  bool _isDeleting = false;
  final TransformationController _transformationController = TransformationController();
  TapDownDetails? _doubleTapDetails;

  // Video Player
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  bool get _isVideo {
    if (widget.photo != null) return widget.photo!.isVideo;
    final path = widget.queueItem?.path ?? widget.directPath ?? '';
    final lower = path.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.3gp');
  }

  String get _format {
    if (widget.photo != null) return widget.photo!.fileFormat;
    final path = widget.queueItem?.path ?? widget.directPath ?? '';
    final ext = path.split('.').last.toUpperCase();
    return ext.isNotEmpty ? ext : 'MEDIA';
  }

  String get _dateString {
    DateTime date = DateTime.now();
    if (widget.photo != null) {
      date = widget.photo!.entity.createDateTime;
    } else if (widget.queueItem != null) {
      date = widget.queueItem!.addedAt;
    }
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  void initState() {
    super.initState();
    _loadFile();
  }

  Future<void> _loadFile() async {
    File? file;
    String? remoteUrl;

    if (widget.photo != null) {
      try {
        file = await widget.photo!.entity.originFile ?? await widget.photo!.entity.file;
      } catch (_) {}
    } else if (widget.queueItem != null) {
      final qItem = widget.queueItem!;
      final f = File(qItem.path);

      if (f.existsSync()) {
        file = f;
      } else if (!qItem.id.startsWith('srv_')) {
        try {
          final entity = await AssetEntity.fromId(qItem.id);
          if (entity != null) {
            final recovered = await entity.originFile ?? await entity.file;
            if (recovered != null && recovered.existsSync()) {
              file = recovered;
            }
          }
        } catch (_) {}
      }

      // Əgər lokalda tapılmadısa və serverdə varsa
      if (file == null && qItem.serverId != null) {
        final settings = ref.read(settingsNotifierProvider);
        remoteUrl = '${settings.serverUrl}/api/v1/vault/files/${qItem.serverId}/download';
      }
    } else if (widget.directPath != null) {
      final f = File(widget.directPath!);
      if (f.existsSync()) file = f;
    }

    if (mounted) {
      setState(() {
        _file = file;
        _remoteUrl = remoteUrl;
        _isLoading = false;
      });

      if (_isVideo) {
        if (file != null) {
          _initLocalVideo(file);
        } else if (remoteUrl != null) {
          _initRemoteVideo(remoteUrl);
        }
      }
    }
  }

  Future<void> _initLocalVideo(File file) async {
    _videoController = VideoPlayerController.file(file);
    try {
      await _videoController!.initialize();
      _videoController!.addListener(() {
        if (mounted) setState(() {});
      });
      _videoController!.play();
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
        });
      }
    } catch (_) {}
  }

  Future<void> _initRemoteVideo(String url) async {
    final settings = ref.read(settingsNotifierProvider);
    _videoController = VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: {'X-Auth-Token': settings.authToken},
    );
    try {
      await _videoController!.initialize();
      _videoController!.addListener(() {
        if (mounted) setState(() {});
      });
      _videoController!.play();
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
        });
      }
    } catch (_) {}
  }

  void _handleDoubleTap() {
    if (_transformationController.value != Matrix4.identity()) {
      _transformationController.value = Matrix4.identity();
    } else {
      final position = _doubleTapDetails?.localPosition ?? Offset.zero;
      final x = -position.dx * 1.5;
      final y = -position.dy * 1.5;
      _transformationController.value = Matrix4(
        2.5, 0, 0, 0,
        0, 2.5, 0, 0,
        0, 0, 1, 0,
        x, y, 0, 1,
      );
    }
  }

  Future<void> _confirmAndDelete() async {
    if (widget.queueItem == null) return;
    final item = widget.queueItem!;
    final hasLocal = File(item.path).existsSync();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
            SizedBox(width: 10),
            Text('Faylı Sil', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          hasLocal
              ? 'Bu faylı server arxivindən və ya telefondan silmək istəyirsiniz?'
              : 'Bu fayl server arxivindən birdəfəlik silinəcək. Davam edilsin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Ləğv et', style: TextStyle(color: Colors.white70)),
          ),
          if (hasLocal)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'server_only'),
              child: const Text('Yalnız Serverdən Sil', style: TextStyle(color: Colors.amberAccent)),
            ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, hasLocal ? 'both' : 'server_only'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              foregroundColor: Colors.white,
            ),
            child: Text(hasLocal ? 'Həm Serverdən, Həm Telefondan' : 'Bəli, Sil'),
          ),
        ],
      ),
    );

    if (result == null || result == 'cancel') return;

    setState(() {
      _isDeleting = true;
    });

    final deleteFromServer = result == 'server_only' || result == 'both';
    final deleteFromDevice = result == 'both';

    final success = await ref.read(uploadNotifierProvider.notifier).deleteVaultItem(
          item,
          deleteFromServer: deleteFromServer,
          deleteFromDevice: deleteFromDevice,
        );

    ref.read(swiperControllerProvider.notifier).loadQueueCounts();

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '✅ Fayl uğurla silindi' : '❌ Silinmə zamanı xəta baş verdi'),
          backgroundColor: success ? Colors.green.shade800 : Colors.redAccent.shade700,
        ),
      );
    }
  }

  @override
  void dispose() {
    _transformationController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            // 1. Mərkəzi Kontent (Zoomable Şəkil və ya Video)
            Center(
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : (_file == null && _remoteUrl == null)
                      ? const Text('Fayl tapılmadı və ya telefondan silinib', style: TextStyle(color: Colors.white70))
                      : _isVideo
                          ? _buildVideoContent()
                          : _buildImageContent(),
            ),

            // 2. Yuxarı İdarəetmə Paneli
            Positioned(
              top: 10,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _format,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      if (widget.queueItem != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.redAccent.shade400, width: 1.2),
                          ),
                          child: _isDeleting
                              ? const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.redAccent),
                                  ),
                                )
                              : IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                                  tooltip: 'Serverdən Sil',
                                  onPressed: _confirmAndDelete,
                                ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // 3. Alt Məlumat Paneli (Yalnız Tarix)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 14, color: Colors.white70),
                      const SizedBox(width: 8),
                      Text(
                        _dateString,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageContent() {
    final settings = ref.watch(settingsNotifierProvider);

    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 0.8,
        maxScale: 5.0,
        child: _file != null
            ? Image.file(
                _file!,
                fit: BoxFit.contain,
              )
            : Image.network(
                _remoteUrl!,
                headers: {'X-Auth-Token': settings.authToken},
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(child: CircularProgressIndicator(color: Colors.lightBlueAccent));
                },
                errorBuilder: (_, __, ___) => const Center(
                  child: Text('Şəkil serverdən yüklənə bilmədi', style: TextStyle(color: Colors.white70)),
                ),
              ),
      ),
    );
  }

  Widget _buildVideoContent() {
    if (_videoController == null || !_isVideoInitialized) {
      return const CircularProgressIndicator(color: Colors.lightBlueAccent);
    }

    final duration = _videoController!.value.duration;
    final position = _videoController!.value.position;
    final isPlaying = _videoController!.value.isPlaying;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () {
            if (isPlaying) {
              _videoController!.pause();
            } else {
              _videoController!.play();
            }
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              AspectRatio(
                aspectRatio: _videoController!.value.aspectRatio,
                child: VideoPlayer(_videoController!),
              ),
              if (!isPlaying)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.play_arrow_rounded, size: 48, color: Colors.white),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Video Slider & Duration
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                ),
                child: Slider(
                  value: position.inMilliseconds.toDouble().clamp(0.0, duration.inMilliseconds.toDouble()),
                  min: 0.0,
                  max: duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0,
                  activeColor: Colors.lightBlueAccent,
                  inactiveColor: Colors.white24,
                  onChanged: (val) {
                    _videoController!.seekTo(Duration(milliseconds: val.toInt()));
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(position),
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      _formatDuration(duration),
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
