import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../gallery_swiper/controllers/swiper_controller.dart';
import '../../gallery_swiper/widgets/media_viewer_modal.dart';
import '../../gallery_swiper/widgets/vault_thumbnail_widget.dart';

class TrashReviewScreen extends ConsumerStatefulWidget {
  const TrashReviewScreen({super.key});

  @override
  ConsumerState<TrashReviewScreen> createState() => _TrashReviewScreenState();
}

class _TrashReviewScreenState extends ConsumerState<TrashReviewScreen> {
  List<QueueItem> _trashItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTrashItems();
  }

  Future<void> _loadTrashItems() async {
    final repo = ref.read(queueRepositoryProvider);
    final items = await repo.getItemsByStatus(QueueStatus.trash);
    if (mounted) {
      setState(() {
        _trashItems = items;
        _isLoading = false;
      });
    }
  }

  Future<void> _restoreSingleItem(QueueItem item) async {
    final repo = ref.read(queueRepositoryProvider);
    await repo.removeItem(item.id);
    await _loadTrashItems();
    ref.read(swiperControllerProvider.notifier).loadQueueCounts();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şəkil zibil qutusundan çıxarıldı'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _deletePermanently() async {
    if (_trashItems.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.danger),
            SizedBox(width: AppSpacing.sm),
            Text('Birdəfəlik Silmə'),
          ],
        ),
        content: Text(
          '${_trashItems.length} ədəd şəkil cihazınızın yaddaşından birdəfəlik silinəcək. Bu əməliyyat geri qaytarıla bilməz.\n\nDavam edilsin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ləğv et'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.textLight,
            ),
            child: const Text('Cihazdan Sil'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _isLoading = true);

      final repo = ref.read(queueRepositoryProvider);
      final List<String> validIds = [];
      final List<String> alreadyDeletedIds = [];

      for (final item in _trashItems) {
        try {
          final entity = await AssetEntity.fromId(item.id);
          if (entity != null) {
            final file = await entity.originFile ?? await entity.file;
            if (file != null && await file.exists()) {
              validIds.add(item.id);
              continue;
            }
          }
        } catch (_) {}
        alreadyDeletedIds.add(item.id);
      }

      // SQLite-dan artıq silinmiş olanları təmizləyirik
      for (final id in alreadyDeletedIds) {
        await repo.removeItem(id);
      }

      if (validIds.isEmpty) {
        await _loadTrashItems();
        ref.read(swiperControllerProvider.notifier).loadQueueCounts();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bütün fayllar artıq cihazdan silinib, siyahı yeniləndi'),
              backgroundColor: AppColors.successDark,
            ),
          );
          if (_trashItems.isEmpty) {
            Navigator.pop(context);
          }
        }
        setState(() => _isLoading = false);
        return;
      }

      try {
        final result = await PhotoManager.editor.deleteWithIds(validIds);
        if (result.isNotEmpty) {
          for (final deletedId in result) {
            await repo.removeItem(deletedId);
          }
          await _loadTrashItems();
          ref.read(swiperControllerProvider.notifier).loadQueueCounts();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${result.length} media faylı uğurla silindi'),
                backgroundColor: AppColors.successDark,
              ),
            );
            if (_trashItems.isEmpty) {
              Navigator.pop(context);
            }
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Silinmə təsdiqlənmədi və ya əməliyyat ləğv edildi'),
                backgroundColor: AppColors.dangerDark,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Silinmə zamanı xəta: $e'),
              backgroundColor: AppColors.dangerDark,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Zibil Qutusu (${_trashItems.length})'),
        actions: [
          if (_trashItems.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.delete_forever, color: AppColors.danger),
              label: const Text('Hamısını Sil', style: TextStyle(color: AppColors.danger)),
              onPressed: _deletePermanently,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _trashItems.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.delete_sweep_outlined, size: 64, color: AppColors.textMuted),
                      SizedBox(height: AppSpacing.m),
                      Text(
                        'Zibil qutusu boşdur',
                        style: TextStyle(fontSize: 16, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: AppSpacing.paddingSm,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: AppSpacing.s,
                    mainAxisSpacing: AppSpacing.s,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: _trashItems.length,
                  itemBuilder: (context, index) {
                    final item = _trashItems[index];
                    return GestureDetector(
                      onTap: () {
                        MediaViewerModal.showFromQueueItem(context, item);
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: AppRadius.radiusM,
                            child: VaultThumbnailWidget(
                              item: item,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: AppSpacing.xs,
                            right: AppSpacing.xs,
                            child: InkWell(
                              onTap: () => _restoreSingleItem(item),
                              child: Container(
                                padding: AppSpacing.paddingXs,
                                decoration: const BoxDecoration(
                                  color: AppColors.overlayDark,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.undo_rounded,
                                  color: AppColors.textLight,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
