import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/photo_item.dart';
import '../../../core/utils/media_cache.dart';
import 'media_viewer_modal.dart';

class PhotoCard extends StatefulWidget {
  final PhotoItem photo;
  final int horizontalOffsetPercentage;
  final int verticalOffsetPercentage;

  const PhotoCard({
    super.key,
    required this.photo,
    this.horizontalOffsetPercentage = 0,
    this.verticalOffsetPercentage = 0,
  });

  @override
  State<PhotoCard> createState() => _PhotoCardState();
}

class _PhotoCardState extends State<PhotoCard> {
  Uint8List? _thumbnailBytes;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant PhotoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.id != widget.photo.id) {
      _loadThumbnail();
    }
  }

  Future<void> _loadThumbnail() async {
    // 1. Əgər yaddaş keşində artıq varsa, 0ms gecikmə ilə anında çək
    final cached = MediaCache.instance.get(widget.photo.id);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _thumbnailBytes = cached;
          _isLoading = false;
        });
      }
      return;
    }

    // 2. Yoxdursa asinxron yüklə
    setState(() => _isLoading = true);
    final bytes = await MediaCache.instance.loadThumbnail(widget.photo.entity);
    if (mounted) {
      setState(() {
        _thumbnailBytes = bytes;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final entity = photo.entity;
    final date = entity.createDateTime;
    final dateString = '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

    final hOffset = widget.horizontalOffsetPercentage;
    final vOffset = widget.verticalOffsetPercentage;

    return Card(
      elevation: 8,
      shadowColor: Colors.black54,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => MediaViewerModal.show(context, photo),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Şəkil və ya Video Keşlənmiş Önizləməsi
            if (_isLoading && _thumbnailBytes == null)
              const Center(child: CircularProgressIndicator())
            else if (_thumbnailBytes != null)
              Image.memory(
                _thumbnailBytes!,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                gaplessPlayback: true,
              )
            else
              const Center(
                child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
              ),

            // 2. Qradiyent Təbəqə
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black45,
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black87,
                  ],
                  stops: [0.0, 0.2, 0.7, 1.0],
                ),
              ),
            ),

            // 3. Yuxarı Format & Video / Qovluq Nişanları (Overflow qorumalı)
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Row(
                children: [
                  // Qovluq Adı
                  if (photo.albumName != null && photo.albumName!.isNotEmpty)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.folder_outlined, size: 14, color: Colors.white70),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                photo.albumName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const Spacer(),

                  const SizedBox(width: 8),

                  // Format və Video Müddəti
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (photo.isVideo)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                              const SizedBox(width: 2),
                              Text(
                                photo.formattedDuration,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          photo.fileFormat,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 4. Mərkəzi İdarəetmə (Şəkillər üçün görünməz/şəffaf, Videolar üçün pleyer ikonu)
            if (photo.isVideo)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white38, width: 2),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    size: 38,
                    color: Colors.white,
                  ),
                ),
              ),

            // 5. Alt Metaməlumat Paneli (Overflow qorumalı)
            Positioned(
              bottom: 14,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 14, color: Colors.white70),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            dateString,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${entity.width} × ${entity.height}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // 6. Dinamik Swipe İndikatorları (Drag zamanı çıxan nişanlar)
            if (hOffset > 15) // Sağa sürüşdürmə -> Zibil (Trash)
              _buildBadge(
                align: Alignment.topRight,
                label: 'ZİBİLƏ AT',
                icon: Icons.delete_outline,
                color: Colors.redAccent,
                opacity: (hOffset / 50).clamp(0.0, 1.0),
              ),
            if (hOffset < -15) // Sola sürüşdürmə -> Saxla (Keep)
              _buildBadge(
                align: Alignment.topLeft,
                label: 'SAXLA',
                icon: Icons.check_circle_outline,
                color: Colors.greenAccent,
                opacity: (hOffset.abs() / 50).clamp(0.0, 1.0),
              ),
            if (vOffset < -15) // Yuxarı sürüşdürmə -> Vault / Server
              _buildBadge(
                align: Alignment.topCenter,
                label: 'SERVERƏ ARXİVLƏ',
                icon: Icons.cloud_upload_outlined,
                color: Colors.lightBlueAccent,
                opacity: (vOffset.abs() / 50).clamp(0.0, 1.0),
              ),
            if (vOffset > 15) // Aşağı sürüşdürmə -> Albom
              _buildBadge(
                align: Alignment.bottomCenter,
                label: 'ALBOM SEÇİMİ',
                icon: Icons.photo_album_outlined,
                color: Colors.purpleAccent,
                opacity: (vOffset / 50).clamp(0.0, 1.0),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge({
    required Alignment align,
    required String label,
    required IconData icon,
    required Color color,
    required double opacity,
  }) {
    return Align(
      alignment: align,
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Opacity(
          opacity: opacity,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              border: Border.all(color: color, width: 2),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
