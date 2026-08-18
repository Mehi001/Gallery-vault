import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/services/upload_service.dart';
import '../controllers/swiper_controller.dart';
import 'vault_thumbnail_widget.dart';
import 'media_viewer_modal.dart';

class DetailedUploadSheet extends ConsumerStatefulWidget {
  const DetailedUploadSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const DetailedUploadSheet(),
    );
  }

  @override
  ConsumerState<DetailedUploadSheet> createState() => _DetailedUploadSheetState();
}

class _DetailedUploadSheetState extends ConsumerState<DetailedUploadSheet> {
  int _selectedFilter = 0; // 0: Hamısı, 1: Serverdə olanlar, 2: Gözləyənlər, 3: Telefonda olanlar

  @override
  void initState() {
    super.initState();
    // Modal açılanda siyahını yeniləyək ki, yeni seçilmişlər dərhal görünsün
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(uploadNotifierProvider.notifier).loadQueuedItems();
    });
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
  }

  bool _isVideoFile(String path) {
    final lower = path.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.3gp');
  }

  @override
  Widget build(BuildContext context) {
    final uploadState = ref.watch(uploadNotifierProvider);
    final uploadNotifier = ref.read(uploadNotifierProvider.notifier);
    final swiperNotifier = ref.read(swiperControllerProvider.notifier);

    final height = MediaQuery.of(context).size.height * 0.88;

    final failedCount = uploadState.items.where((e) => e.status == UploadItemState.failed).length;

    // Filter Items
    final filteredItems = uploadState.items.where((e) {
      if (_selectedFilter == 1) {
        // Yedəklənənlər (Serverdə olanlar)
        return e.isSynced;
      } else if (_selectedFilter == 2) {
        // Yüklənəcəklər (Gözləyənlər)
        return e.item.status == QueueStatus.upload && !e.isSynced && e.status != UploadItemState.failed;
      } else if (_selectedFilter == 3) {
        // Telefonda olanlar (Lokalda mövcuddur)
        return File(e.item.path).existsSync();
      } else if (_selectedFilter == 4) {
        // Xəta alanlar
        return e.status == UploadItemState.failed;
      }
      return true; // Hamısı
    }).toList();

    final syncedCount = uploadState.items.where((e) => e.isSynced).length;
    final pendingCount = uploadState.items.where((e) => e.item.status == QueueStatus.upload && !e.isSynced).length;
    final localCount = uploadState.items.where((e) => File(e.item.path).existsSync()).length;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.only(top: 16, left: 16, right: 16, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Qapaq Hissəsi
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Başlıq və Canlı Sürət
          Row(
            children: [
              const Icon(Icons.cloud_done_rounded, color: Colors.lightBlueAccent, size: 26),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Vault Ehtiyat Nüsxəsi & Qalereya',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              if (uploadState.isSyncing)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.lightBlueAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.lightBlueAccent),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.bolt_rounded, color: Colors.amberAccent, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        uploadState.speedFormatted,
                        style: const TextStyle(
                          color: Colors.lightBlueAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // 3. Tərəqqi və Vəziyyət Kartı
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        uploadState.isSyncing
                            ? 'Sinxronizasiya icra olunur...'
                            : 'Yedəklənib: $syncedCount • Gözləyir: $pendingCount${failedCount > 0 ? " • ⚠️ Xəta: $failedCount" : ""}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ),
                    if (uploadState.isSyncing)
                      Text(
                        '${(uploadState.totalProgress * 100).toInt()}%',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.lightBlueAccent),
                      ),
                  ],
                ),
                if (uploadState.isSyncing) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: uploadState.totalProgress,
                      minHeight: 6,
                      backgroundColor: Colors.grey.shade800,
                      color: Colors.lightBlueAccent,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Həcm: ${_formatBytes(uploadState.uploadedBytes)} / ${_formatBytes(uploadState.totalBytes)}',
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (uploadState.etaFormatted.isNotEmpty)
                        Text(
                          'Qalan: ${uploadState.etaFormatted}',
                          style: const TextStyle(fontSize: 11, color: Colors.amberAccent),
                        ),
                    ],
                  ),
                ],
                if (uploadState.errorMessage != null && !uploadState.isSyncing) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.redAccent.shade400),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, size: 16, color: Colors.redAccent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            uploadState.errorMessage!,
                            style: const TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (uploadState.successMessage != null && !uploadState.isSyncing) ...[
                  const SizedBox(height: 4),
                  Text(
                    uploadState.successMessage!,
                    style: const TextStyle(fontSize: 11, color: Colors.greenAccent, fontWeight: FontWeight.w500),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 4. Filtr Nişanları (Google Photos üslubu)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip(0, 'Hamısı (${uploadState.items.length})'),
                const SizedBox(width: 8),
                _buildFilterChip(1, '☁️ Serverdə ($syncedCount)'),
                const SizedBox(width: 8),
                _buildFilterChip(2, '⏳ Gözləyən ($pendingCount)'),
                const SizedBox(width: 8),
                _buildFilterChip(3, '📱 Telefonda ($localCount)'),
                if (failedCount > 0) ...[
                  const SizedBox(width: 8),
                  _buildFilterChip(4, '⚠️ Xətalar ($failedCount)', isError: true),
                ],
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 5. Google Photos Üslubunda Media Şəbəkəsi (Grid)
          Expanded(
            child: filteredItems.isEmpty
                ? const Center(
                    child: Text('Bu bölmədə media yoxdur', style: TextStyle(color: Colors.grey)),
                  )
                : GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: filteredItems.length,
                    itemBuilder: (context, index) {
                      final itemProgress = filteredItems[index];
                      final item = itemProgress.item;
                      final isLocalExists = File(item.path).existsSync();
                      final isSynced = itemProgress.isSynced;
                      final isUploading = itemProgress.status == UploadItemState.uploading;
                      final isFailed = itemProgress.status == UploadItemState.failed;
                      final isVideo = _isVideoFile(item.path);

                      return GestureDetector(
                        onTap: () {
                          if (isFailed && itemProgress.error != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('⚠️ Xəta: ${itemProgress.error}'),
                                backgroundColor: Colors.redAccent.shade700,
                                duration: const Duration(seconds: 4),
                              ),
                            );
                          } else {
                            MediaViewerModal.showFromQueueItem(context, item);
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isFailed
                                  ? Colors.redAccent
                                  : isUploading
                                      ? Colors.lightBlueAccent
                                      : isSynced
                                          ? Colors.tealAccent.withValues(alpha: 0.3)
                                          : Colors.white12,
                              width: (isUploading || isFailed) ? 2 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // A) Adaptiv Yerli Qapaq Şəkli / Miniatür (Serverə sorğu göndərmədən)
                              VaultThumbnailWidget(
                                item: item,
                                fit: BoxFit.cover,
                              ),

                              // B) Qradiyent Təbəqə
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
                                    stops: [0.0, 0.25, 0.6, 1.0],
                                  ),
                                ),
                              ),

                              // C) Yuxarı Vəziyyət İkonları (Bulud / Telefon Qaydası)
                              Positioned(
                                top: 5,
                                left: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // 1. Əgər telefonda mövcuddursa -> Telefon İkonu
                                      if (isLocalExists)
                                        const Icon(
                                          Icons.phone_android_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),

                                      if (isLocalExists && isSynced)
                                        const SizedBox(width: 3),

                                      // 2. Əgər serverdə yedəklənibsə -> Bulud İkonu
                                      if (isSynced)
                                        const Icon(
                                          Icons.cloud_done_rounded,
                                          size: 14,
                                          color: Colors.lightBlueAccent,
                                        ),
                                    ],
                                  ),
                                ),
                              ),

                              // C2) Xəta İkonu
                              if (isFailed)
                                Positioned(
                                  top: 5,
                                  right: 5,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.shade700,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.priority_high_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),

                              // D) Mərkəzdə Videodursa Play Düyməsi / Yüklənirsə Çarx
                              if (isUploading)
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.lightBlueAccent,
                                      ),
                                    ),
                                  ),
                                )
                              else if (isFailed)
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.black87,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.redAccent),
                                    ),
                                    child: const Text(
                                      'Xəta',
                                      style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                )
                              else if (isVideo)
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white54, width: 1.5),
                                    ),
                                    child: const Icon(
                                      Icons.play_arrow_rounded,
                                      size: 24,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),

                              // E) Alt Məlumat: YALNIZ TARİX (Ad yoxdur!)
                              Positioned(
                                bottom: 4,
                                left: 4,
                                right: 4,
                                child: Text(
                                  _formatDate(item.addedAt),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          const SizedBox(height: 10),

          // 6. Əməliyyat Düyməsi
          if (uploadState.isSyncing)
            ElevatedButton.icon(
              onPressed: () => uploadNotifier.cancelSync(),
              icon: const Icon(Icons.stop_circle_outlined, color: Colors.white),
              label: const Text('Yükləməni Dayandır'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            )
          else
            ElevatedButton.icon(
              onPressed: (pendingCount == 0 && failedCount == 0)
                  ? null
                  : () async {
                      await uploadNotifier.syncVaultQueue();
                      swiperNotifier.loadQueueCounts();
                    },
              icon: const Icon(Icons.cloud_upload_rounded),
              label: Text(
                (pendingCount == 0 && failedCount == 0)
                    ? 'Bütün Şəkillər Artıq Serverdədir ✅'
                    : (failedCount > 0 && pendingCount == 0)
                        ? 'Xəta verən $failedCount faylı yenidən yoxla 🔄'
                        : 'Yedəkləməni Başlat ($pendingCount yeni fayl)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: failedCount > 0 && pendingCount == 0 ? Colors.amberAccent : Colors.lightBlueAccent,
                foregroundColor: Colors.black87,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(int index, String label, {bool isError = false}) {
    final isSelected = _selectedFilter == index;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isError && isSelected ? Colors.white : (isError ? Colors.redAccent : (isSelected ? Colors.white : Colors.white70)),
        ),
      ),
      selected: isSelected,
      selectedColor: isError ? Colors.redAccent.shade700 : Colors.lightBlue.shade800,
      backgroundColor: Colors.grey.shade900,
      onSelected: (_) {
        setState(() {
          _selectedFilter = index;
        });
      },
    );
  }
}
