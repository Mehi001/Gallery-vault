import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/app_theme.dart';
import 'features/gallery_swiper/screens/gallery_swiper_screen.dart';
import 'core/api/api_client.dart';
import 'core/services/notification_service.dart';
import 'core/services/upload_service.dart';
import 'features/gallery_swiper/controllers/swiper_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final sharedPreferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const GalleryVaultApp(),
    ),
  );
}

class GalleryVaultApp extends ConsumerStatefulWidget {
  const GalleryVaultApp({super.key});

  @override
  ConsumerState<GalleryVaultApp> createState() => _GalleryVaultAppState();
}

class _GalleryVaultAppState extends ConsumerState<GalleryVaultApp> {
  @override
  void initState() {
    super.initState();
    _initApp();
  }

  Future<void> _initApp() async {
    try {
      final notificationService = ref.read(notificationServiceProvider);
      await notificationService.initialize();
      // Arxivlənməmiş şəkilləri yoxla və bildiriş göndər
      await notificationService.checkGalleryAndNotify();
    } catch (_) {}

    try {
      // Tətbiq başladıqda serverdəki bütün ehtiyat nüsxələri tələb et və sinxronlaşdır
      await ref.read(uploadNotifierProvider.notifier).fetchServerVaultFiles(silent: true);
      ref.read(swiperControllerProvider.notifier).loadQueueCounts();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Galeri Tool For You',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const GallerySwiperScreen(),
    );
  }
}
