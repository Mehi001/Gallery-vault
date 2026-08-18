import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class AlbumSelectionSheet extends StatefulWidget {
  final Function(String albumName) onAlbumSelected;

  const AlbumSelectionSheet({
    super.key,
    required this.onAlbumSelected,
  });

  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (context) => AlbumSelectionSheet(
        onAlbumSelected: (album) => Navigator.pop(context, album),
      ),
    );
  }

  @override
  State<AlbumSelectionSheet> createState() => _AlbumSelectionSheetState();
}

class _AlbumSelectionSheetState extends State<AlbumSelectionSheet> {
  final TextEditingController _customAlbumController = TextEditingController();
  final List<String> _suggestedAlbums = [
    'default',
    'Ailə',
    'Sənədlər',
    'Səyahət',
    'İş',
    'Dostlar',
    'Xatirələr',
  ];

  @override
  void dispose() {
    _customAlbumController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
      ),
      padding: EdgeInsets.only(
        left: AppSpacing.l,
        right: AppSpacing.l,
        top: AppSpacing.m,
        bottom: bottomInset + AppSpacing.l,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textLight.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          const Row(
            children: [
              Icon(Icons.photo_album_outlined, color: AppColors.accentPurple),
              SizedBox(width: 10),
              Text(
                'Albom Təyin Et',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          const Text(
            'Şəkli serverdə hansı alboma arxivləmək istəyirsiniz?',
            style: TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.m),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: _suggestedAlbums.map((album) {
              return ActionChip(
                label: Text(album == 'default' ? '📁 Əsas (default)' : '🏷️ $album'),
                backgroundColor: theme.cardColor,
                side: BorderSide(color: AppColors.accentPurple.withValues(alpha: 0.3)),
                onPressed: () {
                  widget.onAlbumSelected(album);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customAlbumController,
                  decoration: const InputDecoration(
                    hintText: 'Yeni albom adı...',
                    prefixIcon: Icon(Icons.add),
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.radiusM,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  final text = _customAlbumController.text.trim();
                  if (text.isNotEmpty) {
                    widget.onAlbumSelected(text);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentPurple,
                  foregroundColor: AppColors.textLight,
                  shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                ),
                child: const Text('Seç'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
