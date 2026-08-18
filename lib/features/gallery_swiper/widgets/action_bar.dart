import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import '../../../core/services/upload_service.dart';
import '../../trash_queue/screens/trash_review_screen.dart';
import '../controllers/swiper_controller.dart';
import 'detailed_upload_sheet.dart';

class ActionBar extends ConsumerWidget {
  final CardSwiperController cardSwiperController;

  const ActionBar({
    super.key,
    required this.cardSwiperController,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(swiperControllerProvider);
    final notifier = ref.read(swiperControllerProvider.notifier);
    final uploadState = ref.watch(uploadNotifierProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.95),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 1. Geri Al (Undo)
          Expanded(
            child: _buildActionItem(
              context,
              icon: Icons.undo_rounded,
              label: 'Geri Al',
              color: state.canUndo ? Colors.amberAccent : Colors.grey.shade600,
              enabled: state.canUndo,
              onTap: () async {
                if (state.canUndo) {
                  HapticFeedback.mediumImpact();
                  final undone = await notifier.undoLastAction();
                  if (undone) {
                    cardSwiperController.undo();
                  }
                }
              },
            ),
          ),

          // 2. Zibil Qutusu Sayğacı
          Expanded(
            child: _buildActionItem(
              context,
              icon: Icons.delete_outline_rounded,
              label: '🗑️ ${state.trashCount}',
              color: state.trashCount > 0 ? Colors.redAccent : Colors.grey,
              enabled: true,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TrashReviewScreen()),
                );
              },
            ),
          ),

          // 3. Serverə Yükləmə Sayğacı & Sinxronizasiya (Sürət və Detallı Ekran)
          Expanded(
            child: _buildActionItem(
              context,
              icon: uploadState.isSyncing
                  ? Icons.sync_rounded
                  : Icons.cloud_upload_outlined,
              label: uploadState.isSyncing
                  ? uploadState.speedFormatted
                  : '☁️ ${state.vaultCount}',
              color: uploadState.isSyncing
                  ? Colors.tealAccent
                  : state.vaultCount > 0
                      ? Colors.lightBlueAccent
                      : Colors.grey,
              enabled: true,
              onTap: () {
                DetailedUploadSheet.show(context);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              radius: 24,
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
