import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/services/upload_service.dart';
import '../controllers/swiper_controller.dart';
import 'vault_thumbnail_widget.dart';
import 'media_viewer_modal.dart';

class CleanupSuggestionsModal extends ConsumerStatefulWidget {
  final int initialDays;

  const CleanupSuggestionsModal({
    super.key,
    this.initialDays = 45,
  });

  static Future<void> show(BuildContext context, {int initialDays = 45}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CleanupSuggestionsModal(initialDays: initialDays),
    );
  }

  @override
  ConsumerState<CleanupSuggestionsModal> createState() => _CleanupSuggestionsModalState();
}

class _CleanupSuggestionsModalState extends ConsumerState<CleanupSuggestionsModal> {
  late int _selectedDays;
  List<QueueItem> _items = [];
  final Set<String> _selectedIds = {};
  bool _isLoading = true;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _selectedDays = widget.initialDays;
    _loadItems();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
    });

    final repo = ref.read(queueRepositoryProvider);
    final items = await repo.getOldSyncedItemsStillOnDevice(days: _selectedDays);

    if (mounted) {
      setState(() {
        _items = items;
        _selectedIds.clear();
        // İlkin olaraq hamısını seçili edirik
        _selectedIds.addAll(items.map((e) => e.id));
        _isLoading = false;
      });
    }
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

  int _calculateSelectedBytes() {
    int total = 0;
    for (final item in _items) {
      if (_selectedIds.contains(item.id)) {
        final f = File(item.path);
        if (f.existsSync()) {
          total += f.lengthSync();
        }
      }
    }
    return total;
  }

  int _calculateTotalBytes() {
    int total = 0;
    for (final item in _items) {
      final f = File(item.path);
      if (f.existsSync()) {
        total += f.lengthSync();
      }
    }
    return total;
  }

  int _getDaysAgo(DateTime date) {
    return DateTime.now().difference(date).inDays;
  }

  Future<void> _handleCleanup() async {
    final selectedItems = _items.where((e) => _selectedIds.contains(e.id)).toList();
    if (selectedItems.isEmpty) return;

    final selectedBytes = _calculateSelectedBytes();
    final formattedSize = _formatBytes(selectedBytes);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.cleaning_services_rounded, color: Colors.lightBlueAccent),
            SizedBox(width: 10),
            Text('Yaddaşı Təmizlə', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Text(
          'Seçilmiş ${selectedItems.length} fayl telefonun yaddaşından silinəcək və ~$formattedSize yer boşalacaq.\n\n'
          '🔒 Bu fayllar ev serverinizdə etibarlı saxlanılıb və istənilən vaxt tətbiqdən baxa bilərsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.lightBlueAccent,
              foregroundColor: Colors.black87,
            ),
            child: const Text('Bəli, Yalnız Telefondan Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isProcessing = true;
    });

    final repo = ref.read(queueRepositoryProvider);
    final deletedCount = await repo.deleteItemsFromDeviceOnly(selectedItems);

    ref.read(swiperControllerProvider.notifier).loadQueueCounts();
    ref.read(uploadNotifierProvider.notifier).loadQueuedItems();

    if (mounted) {
      setState(() {
        _isProcessing = false;
      });
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🎉 $deletedCount fayl telefondan silindi! ~$formattedSize yer boşaldıldı.'),
          backgroundColor: Colors.green.shade800,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.90;
    final totalBytes = _calculateTotalBytes();
    final selectedBytes = _calculateSelectedBytes();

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

          // 2. Başlıq
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.lightBlueAccent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_delete_outlined, color: Colors.lightBlueAccent, size: 24),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Yaddaş Təmizləmə Təklifi',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Yedəklənmiş köhnə faylları telefondan təmizləyin',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 3. Günlər Filtri (30 gün, 45 gün, 60 gün, 90 gün)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildDayChip(30, '30+ gün'),
                const SizedBox(width: 8),
                _buildDayChip(45, '45+ gün (Tövsiyə)'),
                const SizedBox(width: 8),
                _buildDayChip(60, '60+ gün'),
                const SizedBox(width: 8),
                _buildDayChip(90, '90+ gün'),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 4. Məlumat Kartı
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.lightBlue.shade900.withValues(alpha: 0.35),
                  Colors.indigo.shade900.withValues(alpha: 0.25),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.lightBlueAccent.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Aşkarlandı: ${_items.length} fayl (${_formatBytes(totalBytes)})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      'Seçildi: ${_selectedIds.length} fayl',
                      style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '💡 Bu fayllar artıq serverinizdə etibarlı saxlanılıb. Telefondan silinsə belə istədiyiniz vaxt tətbiqdən baxa və yükləyə bilərsiniz.',
                  style: TextStyle(fontSize: 11, color: Colors.white70, height: 1.3),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // 5. Hamısını Seç / Ləğv Et
          if (_items.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Qazanılacaq sahə: ${_formatBytes(selectedBytes)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.greenAccent),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedIds.length == _items.length) {
                        _selectedIds.clear();
                      } else {
                        _selectedIds.clear();
                        _selectedIds.addAll(_items.map((e) => e.id));
                      }
                    });
                  },
                  child: Text(
                    _selectedIds.length == _items.length ? 'Seçimi Ləğv Et' : 'Hamısını Seç',
                    style: const TextStyle(fontSize: 12, color: Colors.lightBlueAccent, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),

          // 6. Media Şəbəkəsi
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Colors.lightBlueAccent))
                : _items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_outline_rounded, size: 52, color: Colors.greenAccent),
                            const SizedBox(height: 12),
                            Text(
                              '$_selectedDays gündən köhnə təmizlənəcək fayl yoxdur',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Telefonunuzun yaddaşı artıq optimallaşdırılıb.',
                              style: TextStyle(color: Colors.grey, fontSize: 12),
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
                        itemCount: _items.length,
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final isSelected = _selectedIds.contains(item.id);
                          final file = File(item.path);
                          final fileSize = file.existsSync() ? _formatBytes(file.lengthSync()) : '';
                          final daysAgo = _getDaysAgo(item.addedAt);

                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedIds.remove(item.id);
                                } else {
                                  _selectedIds.add(item.id);
                                }
                              });
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? Colors.amberAccent : Colors.white12,
                                  width: isSelected ? 2.5 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  // Miniatür
                                  VaultThumbnailWidget(item: item),

                                  // Qradiyent
                                  Container(
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.black45,
                                          Colors.transparent,
                                          Colors.black87,
                                        ],
                                        stops: [0.0, 0.4, 1.0],
                                      ),
                                    ),
                                  ),

                                  // Seçim Checkbox-u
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
                                        size: 13,
                                        color: isSelected ? Colors.black : Colors.transparent,
                                      ),
                                    ),
                                  ),

                                  // Şəkilə baxış düyməsi
                                  Positioned(
                                    top: 5,
                                    left: 5,
                                    child: GestureDetector(
                                      onTap: () => MediaViewerModal.showFromQueueItem(context, item),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.6),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(Icons.fullscreen_rounded, size: 14, color: Colors.white),
                                      ),
                                    ),
                                  ),

                                  // Alt Məlumat (Gün + Ölçü)
                                  Positioned(
                                    bottom: 4,
                                    left: 4,
                                    right: 4,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '$daysAgo gün əvvəl',
                                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                        if (fileSize.isNotEmpty)
                                          Text(
                                            fileSize,
                                            style: const TextStyle(color: Colors.amberAccent, fontSize: 9),
                                          ),
                                      ],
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

          // 7. Təsdiq və İcra Düyməsi
          if (_items.isNotEmpty)
            ElevatedButton.icon(
              onPressed: (_selectedIds.isEmpty || _isProcessing) ? null : _handleCleanup,
              icon: _isProcessing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black87),
                    )
                  : const Icon(Icons.delete_outline_rounded),
              label: Text(
                _isProcessing
                    ? 'Təmizlənir...'
                    : 'Telefondan Sil (${_selectedIds.length} fayl, ~${_formatBytes(selectedBytes)})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amberAccent,
                foregroundColor: Colors.black87,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDayChip(int days, String label) {
    final isSelected = _selectedDays == days;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Colors.white : Colors.white70,
        ),
      ),
      selected: isSelected,
      selectedColor: Colors.lightBlue.shade800,
      backgroundColor: Colors.grey.shade900,
      onSelected: (_) {
        setState(() {
          _selectedDays = days;
        });
        _loadItems();
      },
    );
  }
}
