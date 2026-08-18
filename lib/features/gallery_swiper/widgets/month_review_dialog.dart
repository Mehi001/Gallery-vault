import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../trash_queue/screens/trash_review_screen.dart';
import '../controllers/swiper_controller.dart';
import 'detailed_upload_sheet.dart';

class MonthReviewDialog extends ConsumerWidget {
  const MonthReviewDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (context) => const MonthReviewDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(swiperControllerProvider);
    final notifier = ref.read(swiperControllerProvider.notifier);

    final monthLabel = state.currentMonth?.label ?? 'Cari Ay';
    final keptCount = (state.totalCount - state.trashCount - state.vaultCount).clamp(0, state.totalCount);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderLight24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              const Icon(Icons.celebration_rounded, color: AppColors.accentAmber, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$monthLabel İcmalı',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Bu ayın bütün şəkil və videoları nəzərdən keçirildi. Qərarlarınızı təsdiqləyin və ya əvvəlki aya keçin.',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.l),
          Row(
            children: [
              _buildStatCard(
                title: 'Saxlanıldı',
                count: keptCount,
                icon: Icons.check_circle_outline,
                color: AppColors.success,
              ),
              const SizedBox(width: 10),
              _buildStatCard(
                title: 'Zibil Qutusu',
                count: state.trashCount,
                icon: Icons.delete_outline,
                color: AppColors.danger,
              ),
              const SizedBox(width: 10),
              _buildStatCard(
                title: 'Serverə Arxiv',
                count: state.vaultCount,
                icon: Icons.cloud_upload_outlined,
                color: AppColors.accentBlue,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (state.trashCount > 0)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TrashReviewScreen()),
                );
              },
              icon: const Icon(Icons.delete_sweep, color: AppColors.textLight),
              label: Text('Zibil Qutusunu Təsdiqlə və Sil (${state.trashCount})'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.dangerDark,
                foregroundColor: AppColors.textLight,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
          if (state.trashCount > 0) const SizedBox(height: 10),
          if (state.vaultCount > 0)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                DetailedUploadSheet.show(context);
              },
              icon: const Icon(Icons.cloud_done, color: AppColors.textLight),
              label: Text('Serverə Yükləmə Detalları (${state.vaultCount})'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textLight,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
          if (state.vaultCount > 0) const SizedBox(height: 10),
          if (notifier.hasPreviousMonth)
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                notifier.loadPreviousMonth();
              },
              icon: const Icon(Icons.history_rounded, color: AppColors.accentAmber),
              label: const Text(
                '📅 Daha Əvvəlki Aya Keç',
                style: TextStyle(color: AppColors.accentAmber, fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.accentAmber),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
            ),
          const SizedBox(height: AppSpacing.s),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Prosesi Bitir / Pəncərəni Bağla'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: AppSpacing.s),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: AppRadius.radiusL,
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.textLight70),
            ),
          ],
        ),
      ),
    );
  }
}
