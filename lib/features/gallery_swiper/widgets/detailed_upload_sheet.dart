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
  bool _isSelectionMode = false;
  final Set<String> _selectedItemIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(uploadNotifierProvider.notifier).loadQueuedItems();
      // Serverdən də son vəziyyəti çəkək
      ref.read(uploadNotifierProvider.notifier).fetchServerVaultFiles(silent: true);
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

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedItemIds.contains(id)) {
        _selectedItemIds.remove(id);
        if (_selectedItemIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedItemIds.add(id);
        _isSelectionMode = true;
      }
    });
  }

  void _selectAll(List<UploadItemProgress> items) {
    setState(() {
      if (_selectedItemIds.length == items.length) {
        _selectedItemIds.clear();
        _isSelectionMode = false;
      } else {
        _selectedItemIds.clear();
        _selectedItemIds.addAll(items.map((e) => e.item.id));
        _isSelectionMode = true;
      }
    });
  }

  Future<void> _handleBatchDelete(List<QueueItem> allItems) async {
    final itemsToDelete = allItems.where((e) => _selectedItemIds.contains(e.id)).toList();
    if (itemsToDelete.isEmpty) return;

    final hasLocal = itemsToDelete.any((e) => File(e.path).existsSync());

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent),
            const SizedBox(width: 10),
            Text('${itemsToDelete.length} Faylı Sil', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        content: Text(
          hasLocal
              ? 'Seçilmiş ${itemsToDelete.length} faylı necə silmək istəyirsiniz?'
              : 'Seçilmiş ${itemsToDelete.length} fayl server arxivindən birdəfəlik silinəcək. Davam edilsin?',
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

    final deleteFromServer = result == 'server_only' || result == 'both';
    final deleteFromDevice = result == 'both';

    final deletedCount = await ref.read(uploadNotifierProvider.notifier).deleteBatchVaultItems(
          itemsToDelete,
          deleteFromServer: deleteFromServer,
          deleteFromDevice: deleteFromDevice,
        );

    ref.read(swiperControllerProvider.notifier).loadQueueCounts();

    setState(() {
      _selectedItemIds.clear();
      _isSelectionMode = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ $deletedCount fayl uğurla silindi'),
          backgroundColor: Colors.green.shade800,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uploadState = ref.watch(uploadNotifierProvider);
    final uploadNotifier = ref.read(uploadNotifierProvider.notifier);
    final swiperNotifier = ref.read(swiperControllerProvider.notifier);

    final height = MediaQuery.of(context).size.height * 0.90;

    final failedCount = uploadState.items.where((e) => e.status == UploadItemState.failed).length;

    // Filter Items
    final filteredItems = uploadState.items.where((e) {
      if (_selectedFilter == 1) {
        return e.isSynced;
      } else if (_selectedFilter == 2) {
        return e.item.status == QueueStatus.upload && !e.isSynced && e.status != UploadItemState.failed;
      } else if (_selectedFilter == 3) {
        return File(e.item.path).existsSync();
      } else if (_selectedFilter == 4) {
        return e.status == UploadItemState.failed;
      }
      return true;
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
          // 1. Qapaq Tutacağı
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

          // 2. Başlıq, Canlı Sürət və Server Sync Düyməsi
          Row(
            children: [
              const Icon(Icons.cloud_done_rounded, color: Colors.lightBlueAccent, size: 26),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Vault Ehtiyat Nüsxəsi & Arxiv',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              // Serverdən Yeniləmə Düyməsi
              IconButton(
                icon: uploadState.isFetchingServer
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.lightBlueAccent),
                      )
                    : const Icon(Icons.sync_rounded, color: Colors.lightBlueAccent, size: 24),
                tooltip: 'Serverlə Sinxronlaşdır',
                onPressed: uploadState.isFetchingServer
                    ? null
                    : () async {
                        await uploadNotifier.fetchServerVaultFiles(silent: false);
                        swiperNotifier.loadQueueCounts();
                      },
              ),
              // Çoxlu Seçim Rejimi Düyməsi
              IconButton(
                icon: Icon(
                  _isSelectionMode ? Icons.check_box_rounded : Icons.checklist_rtl_rounded,
                  color: _isSelectionMode ? Colors.amberAccent : Colors.white70,
                  size: 24,
                ),
                tooltip: _isSelectionMode ? 'Seçimi Bitir' : 'Çoxlu Seçim',
                onPressed: () {
                  setState(() {
                    _isSelectionMode = !_isSelectionMode;
                    if (!_isSelectionMode) {
                      _selectedItemIds.clear();
                    }
                  });
                },
              ),
            ],
          ),

          const SizedBox(height: 8),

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
                            : 'Arxivdə: $syncedCount • Gözləyir: $pendingCount${failedCount > 0 ? " • ⚠️ Xəta: $failedCount" : ""}',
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

          // 4. Filtr Nişanları və Seçim Əməliyyatları
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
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
              ),
              if (_isSelectionMode)
                TextButton(
                  onPressed: () => _selectAll(filteredItems),
                  child: Text(
                    _selectedItemIds.length == filteredItems.length ? 'Bütün Ləğv' : 'Hamısını Seç',
                    style: const TextStyle(fontSize: 12, color: Colors.lightBlueAccent, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          // 5. Google Photos Üslubunda Media Şəbəkəsi (Grid)
          Expanded(
            child: filteredItems.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.white24),
                        const SizedBox(height: 10),
                        const Text('Bu bölmədə media yoxdur', style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => uploadNotifier.fetchServerVaultFiles(silent: false),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Serverdən Yoxla'),
                        ),
                      ],
                    ),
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
                      final isSelected = _selectedItemIds.contains(item.id);

                      return GestureDetector(
                        onTap: () {
                          if (_isSelectionMode) {
                            _toggleSelection(item.id);
                          } else {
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
                          }
                        },
                        onLongPress: () {
                          _toggleSelection(item.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.amberAccent
                                  : isFailed
                                      ? Colors.redAccent
                                      : isUploading
                                          ? Colors.lightBlueAccent
                                          : isSynced
                                              ? Colors.tealAccent.withValues(alpha: 0.3)
                                              : Colors.white12,
                              width: (isSelected || isUploading || isFailed) ? 2.5 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // A) Miniatür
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

                              // C) Vəziyyət İkonları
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
                                      if (isLocalExists)
                                        const Icon(
                                          Icons.phone_android_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      if (isLocalExists && isSynced)
                                        const SizedBox(width: 3),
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

                              // C2) Seçim Checkbox-u
                              if (_isSelectionMode)
                                Positioned(
                                  top: 5,
                                  right: 5,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: isSelected ? Colors.amberAccent : Colors.black54,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 1.5),
                                    ),
                                    padding: const EdgeInsets.all(3),
                                    child: Icon(
                                      Icons.check,
                                      size: 14,
                                      color: isSelected ? Colors.black : Colors.transparent,
                                    ),
                                  ),
                                ),

                              // D) Mərkəzdə Play / Yükləmə Çarxı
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

                              // E) Alt Tarix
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

          // 6. Əməliyyat Paneli
          if (_isSelectionMode && _selectedItemIds.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _handleBatchDelete(uploadState.items.map((e) => e.item).toList()),
                    icon: const Icon(Icons.delete_forever_rounded, color: Colors.white),
                    label: Text(
                      'Seçilmişləri Sil (${_selectedItemIds.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () {
                    setState(() {
                      _selectedItemIds.clear();
                      _isSelectionMode = false;
                    });
                  },
                ),
              ],
            )
          else if (uploadState.isSyncing)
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
