import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';
import '../../../core/database/queue_repository.dart';
import '../models/photo_item.dart';

class MediaViewerModal extends StatefulWidget {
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
  State<MediaViewerModal> createState() => _MediaViewerModalState();
}

class _MediaViewerModalState extends State<MediaViewerModal> {
  File? _file;
  bool _isLoading = true;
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
    if (widget.photo != null) {
      file = await widget.photo!.entity.originFile ?? await widget.photo!.entity.file;
    } else if (widget.queueItem != null) {
      final f = File(widget.queueItem!.path);
      if (f.existsSync()) {
        file = f;
      } else {
        try {
          final entity = await AssetEntity.fromId(widget.queueItem!.id);
          if (entity != null) {
            final recovered = await entity.originFile ?? await entity.file;
            if (recovered != null && recovered.existsSync()) {
              file = recovered;
            }
          }
        } catch (_) {}
      }
    } else if (widget.directPath != null) {
      final f = File(widget.directPath!);
      if (f.existsSync()) file = f;
    }

    if (mounted) {
      setState(() {
        _file = file;
        _isLoading = false;
      });

      if (_isVideo && file != null) {
        _initVideo(file);
      }
    }
  }

  Future<void> _initVideo(File file) async {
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
                  : _file == null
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
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 0.8,
        maxScale: 5.0,
        child: Image.file(
          _file!,
          fit: BoxFit.contain,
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
