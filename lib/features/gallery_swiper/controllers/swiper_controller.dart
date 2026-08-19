import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/photo_item.dart';
import '../models/month_bucket.dart';
import '../../../core/database/queue_repository.dart';
import '../../../core/utils/hash_util.dart';
import '../../../core/utils/media_cache.dart';

class SwipeHistoryItem {
  final PhotoItem photo;
  final QueueStatus? queueStatus;
  final String? queueItemId;

  SwipeHistoryItem({
    required this.photo,
    this.queueStatus,
    this.queueItemId,
  });
}

class SwiperState {
  final List<PhotoItem> photos;
  final bool isLoading;
  final bool isPermissionDenied;
  final int trashCount;
  final int vaultCount;
  final int totalCount;
  final int viewedCount;
  final bool canUndo;
  final List<MonthBucket> availableMonths;
  final MonthBucket? currentMonth;
  final List<AssetPathEntity> availableAlbums;
  final AssetPathEntity? selectedAlbum;
  final bool isMonthCompleted;

  SwiperState({
    this.photos = const [],
    this.isLoading = true,
    this.isPermissionDenied = false,
    this.trashCount = 0,
    this.vaultCount = 0,
    this.totalCount = 0,
    this.viewedCount = 0,
    this.canUndo = false,
    this.availableMonths = const [],
    this.currentMonth,
    this.availableAlbums = const [],
    this.selectedAlbum,
    this.isMonthCompleted = false,
  });

  SwiperState copyWith({
    List<PhotoItem>? photos,
    bool? isLoading,
    bool? isPermissionDenied,
    int? trashCount,
    int? vaultCount,
    int? totalCount,
    int? viewedCount,
    bool? canUndo,
    List<MonthBucket>? availableMonths,
    MonthBucket? currentMonth,
    List<AssetPathEntity>? availableAlbums,
    AssetPathEntity? selectedAlbum,
    bool? isMonthCompleted,
  }) {
    return SwiperState(
      photos: photos ?? this.photos,
      isLoading: isLoading ?? this.isLoading,
      isPermissionDenied: isPermissionDenied ?? this.isPermissionDenied,
      trashCount: trashCount ?? this.trashCount,
      vaultCount: vaultCount ?? this.vaultCount,
      totalCount: totalCount ?? this.totalCount,
      viewedCount: viewedCount ?? this.viewedCount,
      canUndo: canUndo ?? this.canUndo,
      availableMonths: availableMonths ?? this.availableMonths,
      currentMonth: currentMonth ?? this.currentMonth,
      availableAlbums: availableAlbums ?? this.availableAlbums,
      selectedAlbum: selectedAlbum ?? this.selectedAlbum,
      isMonthCompleted: isMonthCompleted ?? this.isMonthCompleted,
    );
  }
}

class SwiperController extends StateNotifier<SwiperState> {
  final QueueRepository _queueRepo;
  final List<SwipeHistoryItem> _history = [];
  
  List<AssetPathEntity> _allAlbums = [];
  AssetPathEntity? _activeAlbum;
  int _currentMonthIndex = 0;

  SwiperController(this._queueRepo) : super(SwiperState()) {
    init();
  }

  Future<void> init() async {
    state = state.copyWith(isLoading: true, isPermissionDenied: false);
    await _initializeGallery();
    await loadQueueCounts();
  }

  FilterOptionGroup _createFilterOptionGroup({DateTime? minDate, DateTime? maxDate}) {
    return FilterOptionGroup(
      imageOption: const FilterOption(
        needTitle: true,
        sizeConstraint: SizeConstraint(ignoreSize: true),
      ),
      videoOption: const FilterOption(
        needTitle: true,
        sizeConstraint: SizeConstraint(ignoreSize: true),
      ),
      createTimeCond: DateTimeCond(
        min: minDate ?? DateTime(2000),
        max: maxDate ?? DateTime.now().add(const Duration(days: 1)),
      ),
      containsPathModified: true,
    );
  }

  Future<void> _initializeGallery() async {
    final PermissionState ps = await PhotoManager.requestPermissionExtend();
    if (!ps.isAuth && !ps.hasAccess) {
      state = state.copyWith(isLoading: false, isPermissionDenied: true);
      return;
    }

    _allAlbums = await PhotoManager.getAssetPathList(
      type: RequestType.all,
      onlyAll: false,
      filterOption: _createFilterOptionGroup(),
    );

    if (_allAlbums.isEmpty) {
      state = state.copyWith(
        photos: [],
        totalCount: 0,
        isLoading: false,
        isPermissionDenied: false,
      );
      return;
    }

    _activeAlbum = _allAlbums.firstWhere(
      (a) => a.isAll,
      orElse: () => _allAlbums.first,
    );

    await _buildMonthlyBuckets();
  }

  Future<void> _buildMonthlyBuckets() async {
    if (_activeAlbum == null) return;

    final totalCount = await _activeAlbum!.assetCountAsync;
    if (totalCount == 0) {
      state = state.copyWith(
        photos: [],
        totalCount: 0,
        availableMonths: [],
        availableAlbums: _allAlbums,
        selectedAlbum: _activeAlbum,
        isLoading: false,
      );
      return;
    }

    final sampleEntities = await _activeAlbum!.getAssetListPaged(page: 0, size: 500);
    final Map<String, MonthBucket> bucketsMap = {};

    for (final entity in sampleEntities) {
      final date = entity.createDateTime;
      final key = '${date.year}_${date.month}';
      if (!bucketsMap.containsKey(key)) {
        bucketsMap[key] = MonthBucket(
          year: date.year,
          month: date.month,
          label: MonthBucket.createLabel(date.year, date.month),
          count: 1,
        );
      } else {
        final existing = bucketsMap[key]!;
        bucketsMap[key] = MonthBucket(
          year: existing.year,
          month: existing.month,
          label: existing.label,
          count: existing.count + 1,
        );
      }
    }

    final sortedMonths = bucketsMap.values.toList()
      ..sort((a, b) {
        final aDate = DateTime(a.year, a.month);
        final bDate = DateTime(b.year, b.month);
        return bDate.compareTo(aDate);
      });

    if (sortedMonths.isEmpty) {
      final now = DateTime.now();
      sortedMonths.add(MonthBucket(
        year: now.year,
        month: now.month,
        label: MonthBucket.createLabel(now.year, now.month),
        count: totalCount,
      ));
    }

    state = state.copyWith(
      availableMonths: sortedMonths,
      availableAlbums: _allAlbums,
      selectedAlbum: _activeAlbum,
    );

    _currentMonthIndex = 0;
    await _loadMonthData(sortedMonths.first);
  }

  Future<void> _loadMonthData(MonthBucket month) async {
    state = state.copyWith(
      isLoading: true,
      currentMonth: month,
      isMonthCompleted: false,
      viewedCount: 0,
    );

    _history.clear();

    if (_activeAlbum == null) {
      state = state.copyWith(isLoading: false);
      return;
    }

    final monthFilter = _createFilterOptionGroup(
      minDate: month.startDate,
      maxDate: month.endDate,
    );

    final filteredAlbums = await PhotoManager.getAssetPathList(
      type: RequestType.all,
      onlyAll: _activeAlbum!.isAll,
      filterOption: monthFilter,
    );

    AssetPathEntity? targetMonthAlbum;
    if (filteredAlbums.isNotEmpty) {
      targetMonthAlbum = filteredAlbums.firstWhere(
        (a) => _activeAlbum!.isAll ? a.isAll : a.id == _activeAlbum!.id,
        orElse: () => filteredAlbums.first,
      );
    }

    List<AssetEntity> entities = [];
    if (targetMonthAlbum != null) {
      final count = await targetMonthAlbum.assetCountAsync;
      entities = await targetMonthAlbum.getAssetListRange(start: 0, end: count);
    }

    if (entities.isEmpty) {
      final allList = await _activeAlbum!.getAssetListPaged(page: 0, size: 200);
      entities = allList.where((e) {
        final d = e.createDateTime;
        return d.year == month.year && d.month == month.month;
      }).toList();
    }

    final swipedIds = await _queueRepo.getAllSwipedIds();
    final photos = entities
        .where((e) => !swipedIds.contains(e.id))
        .map((e) => PhotoItem(
              entity: e,
              albumName: _activeAlbum?.name,
            ))
        .toList();

    // İlk 6 şəklin keşini anında arxa planda yüklə (0ms lag)
    MediaCache.instance.prefetch(entities, count: 6);

    state = state.copyWith(
      photos: photos,
      totalCount: photos.length,
      viewedCount: 0,
      isLoading: false,
      isMonthCompleted: photos.isEmpty,
      canUndo: false,
    );
  }

  Future<void> selectMonth(MonthBucket month) async {
    _currentMonthIndex = state.availableMonths.indexOf(month);
    if (_currentMonthIndex < 0) _currentMonthIndex = 0;
    await _loadMonthData(month);
  }

  Future<void> selectAlbum(AssetPathEntity album) async {
    _activeAlbum = album;
    state = state.copyWith(selectedAlbum: album);
    await _buildMonthlyBuckets();
  }

  Future<void> loadPreviousMonth() async {
    if (_currentMonthIndex + 1 < state.availableMonths.length) {
      _currentMonthIndex++;
      final prevMonth = state.availableMonths[_currentMonthIndex];
      await _loadMonthData(prevMonth);
    }
  }

  bool get hasPreviousMonth => _currentMonthIndex + 1 < state.availableMonths.length;

  Future<void> loadQueueCounts() async {
    final trashCount = await _queueRepo.getCountByStatus(QueueStatus.trash);
    final vaultCount = await _queueRepo.getCountByStatus(QueueStatus.upload);

    state = state.copyWith(
      trashCount: trashCount,
      vaultCount: vaultCount,
      canUndo: _history.isNotEmpty,
    );
  }

  void onSwipeLeft(int index) {
    if (index < state.photos.length) {
      _history.add(SwipeHistoryItem(
        photo: state.photos[index],
        queueStatus: null,
      ));
    }
    _checkProgressAndPrefetch(index);
  }

  void onSwipeRight(int index) {
    _enqueueNonBlocking(index, QueueStatus.trash, albumTag: 'default');
    _checkProgressAndPrefetch(index);
  }

  void onSwipeUp(int index) {
    _enqueueNonBlocking(index, QueueStatus.upload, albumTag: 'default');
    _checkProgressAndPrefetch(index);
  }

  void onSwipeDown(int index, {String albumTag = 'default'}) {
    _enqueueNonBlocking(index, QueueStatus.upload, albumTag: albumTag);
    _checkProgressAndPrefetch(index);
  }

  void _enqueueNonBlocking(int index, QueueStatus status, {required String albumTag}) {
    if (index >= state.photos.length) return;

    final photo = state.photos[index];
    _history.add(SwipeHistoryItem(
      photo: photo,
      queueStatus: status,
      queueItemId: photo.id,
    ));

    // Lokal sayğacları dərhal artır (0ms UI cavabı)
    if (status == QueueStatus.trash) {
      state = state.copyWith(trashCount: state.trashCount + 1);
    } else if (status == QueueStatus.upload) {
      state = state.copyWith(vaultCount: state.vaultCount + 1);
    }

    // SQLite və Hash əməliyyatını arxa planda, UI-ı dondurmadan icra et
    unawaited(_persistQueueItem(photo, status, albumTag));
  }

  Future<void> _persistQueueItem(PhotoItem photo, QueueStatus status, String albumTag) async {
    try {
      final file = await photo.entity.originFile ?? await photo.entity.file;
      if (file != null) {
        final hash = await HashUtil.calculateFileHash(file);
        
        // Əgər bu fayl əvvəlcədən yüklənibsə (synced), təkrar upload növbəsinə salma
        final existingItem = await _queueRepo.getItem(photo.id);
        if (existingItem != null && existingItem.status == QueueStatus.synced && status == QueueStatus.upload) {
          // Artıq yüklənib, toxunmuruq
          await loadQueueCounts();
          return;
        }

        final item = QueueItem(
          id: photo.id,
          path: file.path,
          hash: hash,
          status: status,
          albumTag: albumTag,
          addedAt: DateTime.now(),
        );
        await _queueRepo.addItem(item);
      }
    } catch (_) {}
  }

  void _checkProgressAndPrefetch(int index) {
    final nextViewed = (index + 1).clamp(0, state.totalCount);
    final isCompleted = nextViewed >= state.totalCount;

    state = state.copyWith(
      viewedCount: nextViewed,
      isMonthCompleted: isCompleted,
      canUndo: _history.isNotEmpty,
    );

    // Sıradakı 5 şəklin keşini öncədən yüklə
    if (index + 1 < state.photos.length) {
      final upcoming = state.photos.sublist(index + 1).map((p) => p.entity).toList();
      MediaCache.instance.prefetch(upcoming, count: 5);
    }
  }

  Future<bool> undoLastAction() async {
    if (_history.isEmpty) return false;

    final lastAction = _history.removeLast();
    if (lastAction.queueItemId != null) {
      await _queueRepo.removeItem(lastAction.queueItemId!);
    }

    state = state.copyWith(
      viewedCount: (state.viewedCount - 1).clamp(0, state.totalCount),
      isMonthCompleted: false,
      canUndo: _history.isNotEmpty,
    );

    await loadQueueCounts();
    return true;
  }

  Future<void> openSettings() async {
    await PhotoManager.openSetting();
  }
}

final swiperControllerProvider = StateNotifierProvider<SwiperController, SwiperState>((ref) {
  final queueRepo = ref.watch(queueRepositoryProvider);
  return SwiperController(queueRepo);
});
