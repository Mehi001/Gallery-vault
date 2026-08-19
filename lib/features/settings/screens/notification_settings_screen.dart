import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends ConsumerState<NotificationSettingsScreen> {
  bool _notificationsEnabled = true;
  String _reminderFrequency = 'daily';
  List<String> _reminderTimes = ['20:00'];
  bool _newPhotoAlert = true;
  int _newPhotoThreshold = 50;
  bool _oldMediaCleanupAlert = true;
  int _oldMediaCleanupDays = 45;
  bool _isCheckingGallery = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _loadSettings() {
    final prefs = ref.read(sharedPreferencesProvider);
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      _reminderFrequency = prefs.getString('reminder_frequency') ?? 'daily';
      
      final savedTimes = prefs.getStringList('reminder_times');
      if (savedTimes != null && savedTimes.isNotEmpty) {
        _reminderTimes = List<String>.from(savedTimes);
      } else {
        final singleTime = prefs.getString('reminder_time') ?? '20:00';
        _reminderTimes = [singleTime];
      }

      _newPhotoAlert = prefs.getBool('new_photo_alert') ?? true;
      _newPhotoThreshold = prefs.getInt('new_photo_threshold') ?? 50;
      _oldMediaCleanupAlert = prefs.getBool('old_media_cleanup_alert') ?? true;
      _oldMediaCleanupDays = prefs.getInt('old_media_cleanup_days') ?? 45;
    });
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setBool('notifications_enabled', _notificationsEnabled);
      await prefs.setString('reminder_frequency', _reminderFrequency);
      await prefs.setStringList('reminder_times', _reminderTimes);
      if (_reminderTimes.isNotEmpty) {
        await prefs.setString('reminder_time', _reminderTimes.first);
      }
      await prefs.setBool('new_photo_alert', _newPhotoAlert);
      await prefs.setInt('new_photo_threshold', _newPhotoThreshold);
      await prefs.setBool('old_media_cleanup_alert', _oldMediaCleanupAlert);
      await prefs.setInt('old_media_cleanup_days', _oldMediaCleanupDays);

      // Servisdə bildirişləri yenidən planlaşdır
      await ref.read(notificationServiceProvider).rescheduleAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ayarları saxlayarkən xəta baş verdi: $e'),
            backgroundColor: AppColors.dangerDark,
          ),
        );
      }
    }
  }

  Future<void> _addNewTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 12, minute: 0),
      helpText: 'YENİ XATIRLATMA VAXTI SEÇİN',
    );

    if (picked != null) {
      final hourStr = picked.hour.toString().padLeft(2, '0');
      final minStr = picked.minute.toString().padLeft(2, '0');
      final formatted = '$hourStr:$minStr';

      if (!_reminderTimes.contains(formatted)) {
        setState(() {
          _reminderTimes.add(formatted);
          _reminderTimes.sort();
        });
        await _saveSettings();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bu vaxt artıq siyahıda mövcuddur.'),
              backgroundColor: AppColors.warningDark,
            ),
          );
        }
      }
    }
  }

  Future<void> _editTime(int index) async {
    final parts = _reminderTimes[index].split(':');
    final int initialHour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 20) : 20;
    final int initialMinute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
      helpText: 'XATIRLATMA VAXTINI DƏYİŞDİRİN',
    );

    if (picked != null) {
      final hourStr = picked.hour.toString().padLeft(2, '0');
      final minStr = picked.minute.toString().padLeft(2, '0');
      final formatted = '$hourStr:$minStr';

      setState(() {
        _reminderTimes[index] = formatted;
        _reminderTimes.sort();
      });
      await _saveSettings();
    }
  }

  Future<void> _removeTime(int index) async {
    if (_reminderTimes.length <= 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ən azı 1 xatırlatma vaxtı qalmalıdır. Əgər istəmirsinizsə, tezliyi "Heç vaxt" seçin.'),
            backgroundColor: AppColors.warningDark,
          ),
        );
      }
      return;
    }

    setState(() {
      _reminderTimes.removeAt(index);
    });
    await _saveSettings();
  }

  Future<void> _sendTestNotification() async {
    final service = ref.read(notificationServiceProvider);
    final hasPermission = await service.requestPermission();

    if (hasPermission) {
      await service.showTestNotification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🔔 Test bildirişi göndərildi! Cihazınızın bildirişlər panelini yoxlayın.'),
            backgroundColor: AppColors.successDark,
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Bildiriş göndərmək üçün sistem icazəsi verilməyib.'),
            backgroundColor: AppColors.dangerDark,
          ),
        );
      }
    }
  }

  Future<void> _simulateNewPhotoAlert() async {
    final service = ref.read(notificationServiceProvider);
    final hasPermission = await service.requestPermission();

    if (hasPermission) {
      await service.showUnsyncedPhotosAlert(75);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('📸 Yeni şəkillər xəbərdarlığı sınaqdan keçirildi! (75 şəkil)'),
            backgroundColor: AppColors.successDark,
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Bildiriş göndərmək üçün sistem icazəsi verilməyib.'),
            backgroundColor: AppColors.dangerDark,
          ),
        );
      }
    }
  }

  Future<void> _simulateCleanupAlert() async {
    final service = ref.read(notificationServiceProvider);
    final hasPermission = await service.requestPermission();

    if (hasPermission) {
      await service.showOldSyncedMediaAlert(38, 520 * 1024 * 1024, _oldMediaCleanupDays);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🧹 $_oldMediaCleanupDays+ günlük yaddaş təmizləmə bildirişi sınaqdan keçirildi!'),
            backgroundColor: AppColors.successDark,
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Bildiriş göndərmək üçün sistem icazəsi verilməyib.'),
            backgroundColor: AppColors.dangerDark,
          ),
        );
      }
    }
  }

  Future<void> _checkGalleryNow() async {
    setState(() {
      _isCheckingGallery = true;
    });

    try {
      final service = ref.read(notificationServiceProvider);
      await service.checkGalleryAndNotify();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Qalereya və arxiv yoxlanıldı!'),
            backgroundColor: AppColors.successDark,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Yoxlama zamanı xəta: $e'),
            backgroundColor: AppColors.dangerDark,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingGallery = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          await _saveSettings();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bildiriş Ayarları'),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          padding: AppSpacing.paddingL,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Üst məlumat kartı
              Card(
                elevation: 0,
                color: Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.radiusL,
                  side: BorderSide(color: isDark ? AppColors.borderLight12 : Colors.grey.shade300),
                ),
                child: Padding(
                  padding: AppSpacing.paddingM,
                  child: Column(
                    children: [
                      Icon(
                        Icons.notifications_active_outlined,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: AppSpacing.s),
                      const Text(
                        'Qalereya Bildirişləri & Xatırlatmalar',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Şəkillərinizin vaxtında serverə arxivlənməsi, 45+ günlük köhnə yedəkləri telefondan təmizləyərək yer açmaq və yeni şəkillər yığıldıqda xəbərdarlıq almaq üçün fərdiləşdirin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.l),

              // Bildirişləri Ümumi Aktiv Et
              SwitchListTile(
                value: _notificationsEnabled,
                title: const Text(
                  'Bildirişləri Aktiv Et',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Tətbiqdən gələn bütün bildiriş və xatırlatmaları idarə edir'),
                secondary: const Icon(Icons.power_settings_new),
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: (val) async {
                  setState(() {
                    _notificationsEnabled = val;
                  });
                  await _saveSettings();
                  if (val) {
                    await ref.read(notificationServiceProvider).requestPermission();
                  }
                },
              ),
              const Divider(),

              if (_notificationsEnabled) ...[
                // Planlaşdırılmış Xatırlatmalar Bölməsi
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.s, horizontal: AppSpacing.s),
                  child: Text(
                    'Planlaşdırılmış Xatırlatmalar (Bir neçə vaxt)',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                  ),
                ),

                Card(
                  elevation: 0,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.radiusM,
                    side: BorderSide(color: isDark ? AppColors.borderLight12 : Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.repeat),
                        title: const Text('Xatırlatma Tezliyi'),
                        trailing: DropdownButton<String>(
                          value: _reminderFrequency,
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(value: 'none', child: Text('Heç vaxt')),
                            DropdownMenuItem(value: 'daily', child: Text('Gündəlik')),
                            DropdownMenuItem(value: 'weekly', child: Text('Həftəlik')),
                          ],
                          onChanged: (val) async {
                            if (val != null) {
                              setState(() {
                                _reminderFrequency = val;
                              });
                              await _saveSettings();
                            }
                          },
                        ),
                      ),
                      if (_reminderFrequency != 'none') ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m, vertical: AppSpacing.s),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Xatırlatma Saatları:',
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                  TextButton.icon(
                                    onPressed: _addNewTime,
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('Vaxt Əlavə Et'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ..._reminderTimes.asMap().entries.map((entry) {
                                final index = entry.key;
                                final time = entry.value;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.darkCard : Colors.grey.shade100,
                                    borderRadius: AppRadius.radiusS,
                                    border: Border.all(
                                      color: isDark ? AppColors.borderLight12 : Colors.grey.shade300,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.access_time_filled,
                                        size: 20,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                      const SizedBox(width: 12),
                                      InkWell(
                                        onTap: () => _editTime(index),
                                        child: Text(
                                          time,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context).colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        icon: const Icon(Icons.edit, size: 18),
                                        tooltip: 'Dəyişdir',
                                        onPressed: () => _editTime(index),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerDark),
                                        tooltip: 'Sil',
                                        onPressed: () => _removeTime(index),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.m),

                // 45+ Günlük Yedək Təmizləmə Bölməsi
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.s, horizontal: AppSpacing.s),
                  child: Text(
                    '45+ Günlük Yedək Təmizləmə Bildirişi',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                  ),
                ),

                Card(
                  elevation: 0,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.radiusM,
                    side: BorderSide(color: isDark ? AppColors.borderLight12 : Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _oldMediaCleanupAlert,
                        secondary: const Icon(Icons.auto_delete_outlined, color: Colors.amberAccent),
                        title: const Text('Köhnə Yedəklər üçün Təmizləmə Təklifi'),
                        subtitle: const Text('Yedəkləndiyi tarixdən müəyyən gün keçdikdə telefondan silmə təklifi göndər'),
                        activeThumbColor: Theme.of(context).colorScheme.primary,
                        onChanged: (val) async {
                          setState(() {
                            _oldMediaCleanupAlert = val;
                          });
                          await _saveSettings();
                        },
                      ),
                      if (_oldMediaCleanupAlert) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Minimum Gün Müddəti:'),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.amberAccent.withValues(alpha: 0.15),
                                      borderRadius: AppRadius.radiusS,
                                    ),
                                    child: Text(
                                      '$_oldMediaCleanupDays gün sonra',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.amberAccent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [30, 45, 60, 90].map((days) {
                                  final isSelected = _oldMediaCleanupDays == days;
                                  return ChoiceChip(
                                    label: Text('$days gün'),
                                    selected: isSelected,
                                    onSelected: (selected) async {
                                      if (selected) {
                                        setState(() {
                                          _oldMediaCleanupDays = days;
                                        });
                                        await _saveSettings();
                                      }
                                    },
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.m),

                // Limit Xəbərdarlığı Bölməsi
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.s, horizontal: AppSpacing.s),
                  child: Text(
                    'Yeni Şəkil Paneli & Hədd Xəbərdarlığı',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                  ),
                ),

                Card(
                  elevation: 0,
                  color: Theme.of(context).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.radiusM,
                    side: BorderSide(color: isDark ? AppColors.borderLight12 : Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _newPhotoAlert,
                        secondary: const Icon(Icons.photo_library_outlined),
                        title: const Text('Yeni Şəkillərə görə xəbərdar et'),
                        subtitle: const Text('Qalereyada çoxlu arxivlənməmiş yeni şəkil olduqda bildiriş göndər'),
                        activeThumbColor: Theme.of(context).colorScheme.primary,
                        onChanged: (val) async {
                          setState(() {
                            _newPhotoAlert = val;
                          });
                          await _saveSettings();
                        },
                      ),
                      if (_newPhotoAlert) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Limit Həddi (Şəkil sayı):'),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                      borderRadius: AppRadius.radiusS,
                                    ),
                                    child: Text(
                                      '$_newPhotoThreshold şəkil',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [20, 50, 100, 200].map((count) {
                                  final isSelected = _newPhotoThreshold == count;
                                  return ChoiceChip(
                                    label: Text('$count şəkil'),
                                    selected: isSelected,
                                    onSelected: (selected) async {
                                      if (selected) {
                                        setState(() {
                                          _newPhotoThreshold = count;
                                        });
                                        await _saveSettings();
                                      }
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                              Slider(
                                value: _newPhotoThreshold.toDouble(),
                                min: 10,
                                max: 200,
                                divisions: 19,
                                label: '$_newPhotoThreshold',
                                activeColor: Theme.of(context).colorScheme.primary,
                                onChanged: (val) {
                                  setState(() {
                                    _newPhotoThreshold = val.round();
                                  });
                                },
                                onChangeEnd: (val) async {
                                  await _saveSettings();
                                },
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _isCheckingGallery ? null : _checkGalleryNow,
                                icon: _isCheckingGallery
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.sync_outlined, size: 18),
                                label: const Text('Qalereyanı İndi Yoxla'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),

              // Test bölməsi
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.s, horizontal: AppSpacing.s),
                child: Text(
                  'Sınaq & Test Bölməsi',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textMuted),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _sendTestNotification,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                        backgroundColor: isDark ? AppColors.darkCard : Colors.grey.shade200,
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        elevation: 0,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      icon: const Icon(Icons.notifications_active, size: 16),
                      label: const Text(
                        'Test Bildirişi',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _simulateNewPhotoAlert,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                        backgroundColor: isDark ? AppColors.darkCard : Colors.grey.shade200,
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        elevation: 0,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      icon: const Icon(Icons.photo_library, size: 16),
                      label: const Text(
                        'Hədd Testi',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _simulateCleanupAlert,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                        backgroundColor: isDark ? AppColors.darkCard : Colors.grey.shade200,
                        foregroundColor: Colors.amberAccent,
                        elevation: 0,
                        side: BorderSide(
                          color: Colors.amberAccent.withValues(alpha: 0.3),
                        ),
                      ),
                      icon: const Icon(Icons.cleaning_services, size: 16),
                      label: const Text(
                        '45+ Gün Testi',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
