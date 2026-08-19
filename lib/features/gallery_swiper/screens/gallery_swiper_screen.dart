import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../controllers/swiper_controller.dart';
import '../widgets/photo_card.dart';
import '../widgets/action_bar.dart';
import '../widgets/album_selection_sheet.dart';
import '../widgets/month_review_dialog.dart';
import '../widgets/cleanup_suggestions_modal.dart';
import '../../settings/screens/settings_screen.dart';

class GallerySwiperScreen extends ConsumerStatefulWidget {
  const GallerySwiperScreen({super.key});

  @override
  ConsumerState<GallerySwiperScreen> createState() => _GallerySwiperScreenState();
}

class _GallerySwiperScreenState extends ConsumerState<GallerySwiperScreen> {
  final CardSwiperController _cardSwiperController = CardSwiperController();
  int _oldSyncedCount = 0;
  int _oldSyncedBytes = 0;
  bool _isCleanupBannerDismissed = false;

  @override
  void initState() {
    super.initState();
    _checkOldSyncedItems();
  }

  Future<void> _checkOldSyncedItems() async {
    try {
      final repo = ref.read(queueRepositoryProvider);
      final items = await repo.getOldSyncedItemsStillOnDevice(days: 45);
      int bytes = 0;
      for (final it in items) {
        final f = File(it.path);
        if (f.existsSync()) bytes += f.lengthSync();
      }
      if (mounted) {
        setState(() {
          _oldSyncedCount = items.length;
          _oldSyncedBytes = bytes;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _cardSwiperController.dispose();
    super.dispose();
  }

  void _showMonthPicker(BuildContext context, SwiperState state, SwiperController notifier) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: AppSpacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderLight24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            const Text(
              '📅 Çeşidləmək Üçün Ay Seçin',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Hər ay üçün şəkilləri addım-addım təmizləyib serverə arxivləyə bilərsiniz.',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpacing.m),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: state.availableMonths.length,
                itemBuilder: (context, index) {
                  final month = state.availableMonths[index];
                  final isSelected = state.currentMonth?.label == month.label;

                  return ListTile(
                    leading: Icon(
                      Icons.calendar_month_rounded,
                      color: isSelected ? AppColors.accentBlue : AppColors.textMuted,
                    ),
                    title: Text(
                      month.label,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? AppColors.accentBlue : null,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check, color: AppColors.accentBlue)
                        : null,
                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                    onTap: () {
                      Navigator.pop(context);
                      notifier.selectMonth(month);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFolderPicker(BuildContext context, SwiperState state, SwiperController notifier) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: AppSpacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderLight24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            const Text(
              '📁 Qovluq və ya Albom Seçin',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.m),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: state.availableAlbums.length,
                itemBuilder: (context, index) {
                  final album = state.availableAlbums[index];
                  final isSelected = state.selectedAlbum?.id == album.id;

                  return ListTile(
                    leading: Icon(
                      album.isAll ? Icons.all_inclusive_rounded : Icons.folder_rounded,
                      color: isSelected ? AppColors.accentPurple : AppColors.textMuted,
                    ),
                    title: Text(
                      album.isAll ? 'Bütün Qovluqlar (Unified)' : album.name,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? AppColors.accentPurple : null,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check, color: AppColors.accentPurple)
                        : null,
                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                    onTap: () {
                      Navigator.pop(context);
                      notifier.selectAlbum(album);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCleanupSuggestionBanner(BuildContext context) {
    String sizeStr = '';
    if (_oldSyncedBytes < 1024 * 1024 * 1024) {
      sizeStr = '${(_oldSyncedBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      sizeStr = '${(_oldSyncedBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.amber.shade900.withValues(alpha: 0.35),
            Colors.blueGrey.shade900.withValues(alpha: 0.45),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amberAccent.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_delete_outlined, color: Colors.amberAccent, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '💡 Yaddaşda Yer Açın',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amberAccent),
                ),
                const SizedBox(height: 2),
                Text(
                  '$_oldSyncedCount fayl 45+ gündür serverdədir (~$sizeStr)',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              await CleanupSuggestionsModal.show(context, initialDays: 45);
              _checkOldSyncedItems();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amberAccent,
              foregroundColor: Colors.black87,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 32),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Təmizlə', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white54),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              setState(() {
                _isCleanupBannerDismissed = true;
              });
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(swiperControllerProvider);
    final notifier = ref.read(swiperControllerProvider.notifier);

    final monthTitle = state.currentMonth?.label ?? 'Qalereya';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.folder_open_outlined),
          tooltip: 'Qovluqlar',
          onPressed: () => _showFolderPicker(context, state, notifier),
        ),
        title: InkWell(
          onTap: () => _showMonthPicker(context, state, notifier),
          borderRadius: AppRadius.radiusM,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s, vertical: AppSpacing.xs),
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      monthTitle,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
                Text(
                  '${state.viewedCount} / ${state.totalCount} baxıldı',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Sazlamalar',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Əgər 45+ günlük yedəklənmiş fayllar varsa banneri göstər
            if (_oldSyncedCount > 0 && !_isCleanupBannerDismissed)
              _buildCleanupSuggestionBanner(context),

            Expanded(
              child: state.isLoading
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: AppSpacing.m),
                          Text('Medialar oxunur və qruplaşdırılır...', style: TextStyle(color: AppColors.textMuted)),
                        ],
                      ),
                    )
                  : state.isPermissionDenied
                      ? _buildPermissionView(notifier)
                      : state.isMonthCompleted
                          ? _buildMonthCompletedView(context, state, notifier)
                          : state.photos.isEmpty
                              ? _buildEmptyState(notifier)
                              : Column(
                                  children: [
                                    Expanded(
                                      child: CardSwiper(
                                        controller: _cardSwiperController,
                                        cardsCount: state.photos.length,
                                        numberOfCardsDisplayed: 3,
                                        backCardOffset: const Offset(0, 26),
                                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l, vertical: AppSpacing.sm),
                                        allowedSwipeDirection: const AllowedSwipeDirection.all(),
                                        onSwipe: (previousIndex, currentIndex, direction) {
                                          HapticFeedback.lightImpact();

                                          if (direction == CardSwiperDirection.left) {
                                            notifier.onSwipeLeft(previousIndex);
                                          } else if (direction == CardSwiperDirection.right) {
                                            notifier.onSwipeRight(previousIndex);
                                          } else if (direction == CardSwiperDirection.top) {
                                            notifier.onSwipeUp(previousIndex);
                                          } else if (direction == CardSwiperDirection.bottom) {
                                            AlbumSelectionSheet.show(context).then((selectedAlbum) {
                                              notifier.onSwipeDown(
                                                previousIndex,
                                                albumTag: selectedAlbum ?? 'default',
                                              );
                                            });
                                          }

                                          if (previousIndex + 1 >= state.photos.length) {
                                            WidgetsBinding.instance.addPostFrameCallback((_) {
                                              if (mounted) {
                                                MonthReviewDialog.show(context);
                                              }
                                            });
                                          }

                                          return true;
                                        },
                                        cardBuilder: (context, index, hOffset, vOffset) {
                                          return PhotoCard(
                                            photo: state.photos[index],
                                            horizontalOffsetPercentage: hOffset,
                                            verticalOffsetPercentage: vOffset,
                                          );
                                        },
                                      ),
                                    ),
                                    ActionBar(
                                      cardSwiperController: _cardSwiperController,
                                    ),
                                  ],
                                ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthCompletedView(BuildContext context, SwiperState state, SwiperController notifier) {
    final monthName = state.currentMonth?.label ?? 'Seçilən Ay';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: AppSpacing.paddingL,
              decoration: BoxDecoration(
                color: AppColors.accentAmber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome, size: 56, color: AppColors.accentAmber),
            ),
            const SizedBox(height: AppSpacing.l),
            Text(
              '$monthName Tamamlandı! 🎉',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              'Bu ay üçün bütün foto və videoları nəzərdən keçirdiniz. İndi silmə və arxivləmə qərarlarınızı icra edə və ya daha əvvəlki aya keçə bilərsiniz.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: () => MonthReviewDialog.show(context),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Qərarları Nəzərdən Keçir və Təsdiqlə'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: AppColors.textLight,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 14),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
            if (notifier.hasPreviousMonth) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => notifier.loadPreviousMonth(),
                icon: const Icon(Icons.history_rounded),
                label: const Text('Daha Əvvəlki Aya Keç'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 14),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionView(SwiperController notifier) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_library_outlined, size: 64, color: AppColors.accentAmber),
            const SizedBox(height: AppSpacing.l),
            const Text(
              'Qalereyaya Giriş İcazəsi Tələb Olunur',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              'Bütün şəkil, video və qovluqları (RAW, MP4, Telegram, Instagram və s.) təhlil etmək üçün tam media icazəsi tələb olunur.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              onPressed: () => notifier.init(),
              icon: const Icon(Icons.refresh),
              label: const Text('Yenidən Yoxla'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.sm),
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            TextButton(
              onPressed: () => notifier.openSettings(),
              child: const Text('Cihaz Sazlamalarını Aç'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(SwiperController notifier) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_outline, size: 64, color: AppColors.success),
            const SizedBox(height: AppSpacing.m),
            const Text(
              'Bu ay üçün media tapılmadı',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.s),
            const Text(
              'Seçilmiş qovluq və ya ayda heç bir şəkil və video mövcud deyil.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              onPressed: () => notifier.init(),
              icon: const Icon(Icons.refresh),
              label: const Text('Yenilə'),
              style: ElevatedButton.styleFrom(
                shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
