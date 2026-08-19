import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:photo_manager/photo_manager.dart';
import 'dart:io';
import 'dart:developer' as dev;
import '../api/api_client.dart';
import '../database/queue_repository.dart';

class NotificationService {
  final SharedPreferences _prefs;
  final QueueRepository _queueRepo;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  NotificationService(this._prefs, this._queueRepo);

  Future<void> initialize() async {
    try {
      tz.initializeTimeZones();
    } catch (e) {
      dev.log('Timezone init error: $e');
    }

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    try {
      await _localNotifications.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          // Bildirişə klikləndikdə
        },
      );
    } catch (e) {
      dev.log('Local notifications initialization error: $e');
    }

    // Ayarlara əsasən bildirişləri təhlükəsiz şəkildə planlaşdır
    await rescheduleAll();
  }

  Future<bool> requestPermission() async {
    try {
      if (Platform.isAndroid) {
        final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
            _localNotifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final bool? granted = await androidImplementation?.requestNotificationsPermission();
        return granted ?? false;
      } else if (Platform.isIOS) {
        final bool? granted = await _localNotifications
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            );
        return granted ?? false;
      }
    } catch (e) {
      dev.log('Request permission error: $e');
    }
    return false;
  }

  Future<void> showTestNotification() async {
    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'gallery_vault_test_channel',
        'Test Bildirişləri',
        channelDescription: 'Sistem test bildirişləri üçün',
        importance: Importance.max,
        priority: Priority.high,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );

      await _localNotifications.show(
        id: 999,
        title: 'Test Bildirişi 🔔',
        body: 'Sizin bildiriş sisteminiz tam işlək vəziyyətdədir!',
        notificationDetails: notificationDetails,
      );
    } catch (e) {
      dev.log('Show test notification error: $e');
    }
  }

  Future<void> showUnsyncedPhotosAlert(int unsyncedCount) async {
    if (!(_prefs.getBool('notifications_enabled') ?? true) || 
        !(_prefs.getBool('new_photo_alert') ?? true)) {
      return;
    }

    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'gallery_vault_alerts_channel',
        'Yedəkləmə Xəbərdarlıqları',
        channelDescription: 'Arxivlənməmiş şəkillər üçün xəbərdarlıq',
        importance: Importance.high,
        priority: Priority.high,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );

      await _localNotifications.show(
        id: 1001,
        title: 'Yedəklənməyən Şəkillər Var! 📸',
        body: 'Qalereyanızda $unsyncedCount ədəd arxivlənməmiş media faylı mövcuddur. Arxivləşdirmək üçün tətbiqə daxil olun.',
        notificationDetails: notificationDetails,
      );
    } catch (e) {
      dev.log('Show unsynced alert error: $e');
    }
  }

  /// 45+ gün əvvəl yedəklənmiş və hələ də telefonda saxlanılan media üçün bildiriş
  Future<void> showOldSyncedMediaAlert(int count, int totalBytes, int days) async {
    if (!(_prefs.getBool('notifications_enabled') ?? true) ||
        !(_prefs.getBool('old_media_cleanup_alert') ?? true)) {
      return;
    }

    String formattedSize = '';
    if (totalBytes < 1024 * 1024 * 1024) {
      formattedSize = '${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      formattedSize = '${(totalBytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }

    try {
      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'gallery_vault_cleanup_channel',
        'Yaddaş Təmizləmə Xatırlatmaları',
        channelDescription: 'Serverdə saxlanılan köhnə faylları telefondan silərək yer açmaq üçün',
        importance: Importance.high,
        priority: Priority.high,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );

      await _localNotifications.show(
        id: 1003,
        title: 'Yaddaşda Yer Boşaldın 🧹 ($formattedSize)',
        body: '$days gündən çoxdur serverdə yedəklənmiş $count fayl var. Yer açmaq üçün telefondan silin (Serverdə qalacaq).',
        notificationDetails: notificationDetails,
      );
    } catch (e) {
      dev.log('Show old synced media alert error: $e');
    }
  }

  /// Bütün planlaşdırılmış bildirişləri təhlükəsiz şəkildə quran metod
  Future<void> rescheduleAll() async {
    try {
      // Köhnə planlaşdırılmış bildirişləri təmizlə
      await _localNotifications.cancel(id: 1002);
      for (int id = 1100; id < 1130; id++) {
        await _localNotifications.cancel(id: id);
      }

      final bool enabled = _prefs.getBool('notifications_enabled') ?? true;
      if (!enabled) return;

      final String frequency = _prefs.getString('reminder_frequency') ?? 'daily';
      if (frequency == 'none') return;

      List<String> reminderTimes = _prefs.getStringList('reminder_times') ?? [];
      if (reminderTimes.isEmpty) {
        final singleTime = _prefs.getString('reminder_time') ?? '20:00';
        reminderTimes = [singleTime];
      }

      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'gallery_vault_reminders_channel',
        'Planlı Xatırlatmalar',
        channelDescription: 'Müntəzəm qalereya təmizləmə və arxivləmə xatırlatmaları',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      );

      final tz.TZDateTime now = tz.TZDateTime.now(tz.local);

      for (int i = 0; i < reminderTimes.length; i++) {
        final timeStr = reminderTimes[i];
        final parts = timeStr.split(':');
        final int hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 20) : 20;
        final int minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

        tz.TZDateTime scheduledDate = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        );

        if (scheduledDate.isBefore(now)) {
          scheduledDate = scheduledDate.add(const Duration(days: 1));
        }

        final int notifId = 1100 + i;

        if (frequency == 'daily') {
          await _scheduleSafely(
            id: notifId,
            title: 'Qalereyanı Təmizləmək Vaxtıdır 🧹',
            body: 'Günün şəkillərini gözdən keçirin və ev serverinizə arxivləyin.',
            scheduledDate: scheduledDate,
            notificationDetails: notificationDetails,
            matchDateTimeComponents: DateTimeComponents.time,
          );
        } else if (frequency == 'weekly') {
          while (scheduledDate.weekday != DateTime.sunday) {
            scheduledDate = scheduledDate.add(const Duration(days: 1));
          }
          await _scheduleSafely(
            id: notifId,
            title: 'Həftəlik Qalereya Təmizliyi 🗓️',
            body: 'Bu həftə çəkilən şəkil və videoları arxivləməyi və lazımsızları silməyi unutmayın.',
            scheduledDate: scheduledDate,
            notificationDetails: notificationDetails,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          );
        }
      }
    } catch (e) {
      dev.log('rescheduleAll error: $e');
    }
  }

  Future<void> _scheduleSafely({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required DateTimeComponents matchDateTimeComponents,
  }) async {
    try {
      await _localNotifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    } catch (exactError) {
      try {
        await _localNotifications.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchDateTimeComponents,
        );
      } catch (inexactError) {
        try {
          await _localNotifications.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: notificationDetails,
            androidScheduleMode: AndroidScheduleMode.inexact,
            matchDateTimeComponents: matchDateTimeComponents,
          );
        } catch (_) {}
      }
    }
  }

  /// Qalereyadakı yeni şəkilləri və 45+ günlük köhnə yedəkləri yoxlayır
  Future<void> checkGalleryAndNotify() async {
    final bool enabled = _prefs.getBool('notifications_enabled') ?? true;
    if (!enabled) return;

    // 1. Yeni arxivlənməmiş şəkillərin yoxlanışı
    final bool alertEnabled = _prefs.getBool('new_photo_alert') ?? true;
    if (alertEnabled) {
      try {
        final PermissionState permission = await PhotoManager.requestPermissionExtend();
        if (permission.isAuth) {
          final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
            type: RequestType.common,
          );
          if (paths.isNotEmpty) {
            int totalGalleryCount = 0;
            for (final path in paths) {
              if (path.isAll) {
                totalGalleryCount = await path.assetCountAsync;
                break;
              }
            }

            final allItems = await _queueRepo.getAllVaultAndQueueItems();
            final int syncedCount = allItems.length;
            final int unsyncedCount = totalGalleryCount - syncedCount;
            final int threshold = _prefs.getInt('new_photo_threshold') ?? 50;

            if (unsyncedCount >= threshold && unsyncedCount > 0) {
              await showUnsyncedPhotosAlert(unsyncedCount);
            }
          }
        }
      } catch (_) {}
    }

    // 2. 45+ gün əvvəl yedəklənmiş və hələ də telefonda yer tutan faylların yoxlanışı
    final bool cleanupAlertEnabled = _prefs.getBool('old_media_cleanup_alert') ?? true;
    if (cleanupAlertEnabled) {
      try {
        final int days = _prefs.getInt('old_media_cleanup_days') ?? 45;
        final oldItems = await _queueRepo.getOldSyncedItemsStillOnDevice(days: days);

        if (oldItems.isNotEmpty) {
          int totalBytes = 0;
          for (final item in oldItems) {
            final f = File(item.path);
            if (f.existsSync()) {
              totalBytes += f.lengthSync();
            }
          }

          if (totalBytes > 0) {
            await showOldSyncedMediaAlert(oldItems.length, totalBytes, days);
          }
        }
      } catch (_) {}
    }
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final queueRepo = ref.watch(queueRepositoryProvider);
  return NotificationService(prefs, queueRepo);
});
