import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart' as import_pm;
import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../database/queue_repository.dart';

enum UploadItemState { queued, uploading, completed, failed, skipped }

class UploadItemProgress {
  final QueueItem item;
  final UploadItemState status;
  final double progress;
  final int bytesSent;
  final int totalBytes;
  final String? error;

  const UploadItemProgress({
    required this.item,
    this.status = UploadItemState.queued,
    this.progress = 0.0,
    this.bytesSent = 0,
    this.totalBytes = 0,
    this.error,
  });

  bool get isSynced => item.status == QueueStatus.synced || status == UploadItemState.completed || status == UploadItemState.skipped;

  UploadItemProgress copyWith({
    QueueItem? item,
    UploadItemState? status,
    double? progress,
    int? bytesSent,
    int? totalBytes,
    String? error,
  }) {
    return UploadItemProgress(
      item: item ?? this.item,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      bytesSent: bytesSent ?? this.bytesSent,
      totalBytes: totalBytes ?? this.totalBytes,
      error: error ?? this.error,
    );
  }
}

class UploadSyncState {
  final bool isSyncing;
  final bool isFetchingServer;
  final int totalCount;
  final int completedCount;
  final int failedCount;
  final double totalProgress; // 0.0 - 1.0
  final int totalBytes;
  final int uploadedBytes;
  final double speedBytesPerSec;
  final String speedFormatted;
  final String etaFormatted;
  final String? currentItemName;
  final String? errorMessage;
  final String? successMessage;
  final List<UploadItemProgress> items;

  const UploadSyncState({
    this.isSyncing = false,
    this.isFetchingServer = false,
    this.totalCount = 0,
    this.completedCount = 0,
    this.failedCount = 0,
    this.totalProgress = 0.0,
    this.totalBytes = 0,
    this.uploadedBytes = 0,
    this.speedBytesPerSec = 0.0,
    this.speedFormatted = '0 KB/s',
    this.etaFormatted = '',
    this.currentItemName,
    this.errorMessage,
    this.successMessage,
    this.items = const [],
  });

  UploadSyncState copyWith({
    bool? isSyncing,
    bool? isFetchingServer,
    int? totalCount,
    int? completedCount,
    int? failedCount,
    double? totalProgress,
    int? totalBytes,
    int? uploadedBytes,
    double? speedBytesPerSec,
    String? speedFormatted,
    String? etaFormatted,
    String? currentItemName,
    String? errorMessage,
    String? successMessage,
    List<UploadItemProgress>? items,
  }) {
    return UploadSyncState(
      isSyncing: isSyncing ?? this.isSyncing,
      isFetchingServer: isFetchingServer ?? this.isFetchingServer,
      totalCount: totalCount ?? this.totalCount,
      completedCount: completedCount ?? this.completedCount,
      failedCount: failedCount ?? this.failedCount,
      totalProgress: totalProgress ?? this.totalProgress,
      totalBytes: totalBytes ?? this.totalBytes,
      uploadedBytes: uploadedBytes ?? this.uploadedBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      speedFormatted: speedFormatted ?? this.speedFormatted,
      etaFormatted: etaFormatted ?? this.etaFormatted,
      currentItemName: currentItemName,
      errorMessage: errorMessage,
      successMessage: successMessage,
      items: items ?? this.items,
    );
  }
}

class UploadNotifier extends StateNotifier<UploadSyncState> {
  final Dio _dio;
  final QueueRepository _queueRepo;
  bool _cancelRequested = false;

  UploadNotifier(this._dio, this._queueRepo) : super(const UploadSyncState()) {
    _init();
  }

  Future<void> _init() async {
    await loadQueuedItems();
    // Serverdəki mövcud arxiv fayllarını arxa planda sinxronlaşdır
    fetchServerVaultFiles(silent: true);
  }

  Future<void> loadQueuedItems() async {
    final allVaultItems = await _queueRepo.getAllVaultAndQueueItems();
    final itemProgressList = allVaultItems.map((e) {
      if (e.status == QueueStatus.synced) {
        return UploadItemProgress(
          item: e,
          status: UploadItemState.completed,
          progress: 1.0,
        );
      }
      return UploadItemProgress(item: e);
    }).toList();

    int totalBytes = 0;
    int pendingCount = 0;
    int syncedCount = 0;

    for (final item in allVaultItems) {
      if (item.status == QueueStatus.upload) {
        pendingCount++;
        final file = File(item.path);
        if (file.existsSync()) {
          totalBytes += file.lengthSync();
        }
      } else if (item.status == QueueStatus.synced) {
        syncedCount++;
      }
    }

    state = state.copyWith(
      totalCount: pendingCount,
      completedCount: syncedCount,
      totalBytes: totalBytes,
      items: itemProgressList,
    );
  }

  /// Tətbiq başladıqda və ya əl ilə yeniləndikdə serverdəki bütün arxiv fayllarını tələb edir
  Future<void> fetchServerVaultFiles({bool silent = false}) async {
    if (state.isFetchingServer) return;
    if (!silent) {
      state = state.copyWith(isFetchingServer: true);
    }

    try {
      final response = await _dio.get(
        ApiEndpoints.files,
        queryParameters: {'limit': 5000, 'offset': 0},
      );

      if (response.statusCode == 200 && response.data is List) {
        final serverList = (response.data as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        final addedOrUpdated = await _queueRepo.syncServerFiles(serverList);
        await loadQueuedItems();

        if (!silent) {
          state = state.copyWith(
            isFetchingServer: false,
            successMessage: 'Serverdən ${serverList.length} fayl uğurla sinxronlaşdırıldı ($addedOrUpdated yeni)',
          );
        }
      } else {
        if (!silent) {
          state = state.copyWith(
            isFetchingServer: false,
            errorMessage: 'Serverdən fayllar oxuna bilmədi (Status: ${response.statusCode})',
          );
        }
      }
    } catch (e) {
      if (!silent) {
        state = state.copyWith(
          isFetchingServer: false,
          errorMessage: 'Serverlə əlaqə qurulmadı: ${_formatErrorMessage(e)}',
        );
      }
    } finally {
      if (state.isFetchingServer) {
        state = state.copyWith(isFetchingServer: false);
      }
    }
  }

  /// Tək bir faylı serverdən və/və ya telefondan silir
  Future<bool> deleteVaultItem(
    QueueItem item, {
    bool deleteFromServer = true,
    bool deleteFromDevice = false,
  }) async {
    try {
      // 1. Serverdən silmə
      if (deleteFromServer) {
        try {
          if (item.serverId != null) {
            await _dio.delete(ApiEndpoints.deleteFile(item.serverId!));
          } else {
            await _dio.delete(ApiEndpoints.deleteFileByHash(item.hash));
          }
        } catch (e) {
          // Əgər 404-dürsə onsuz da serverdə yoxdur, davam et
          if (e is DioException && e.response?.statusCode == 404) {
            // Artıq silinib
          } else {
            // Alternativ olaraq heşlə silməyi yoxla
            try {
              await _dio.delete(ApiEndpoints.deleteFileByHash(item.hash));
            } catch (_) {}
          }
        }
      }

      // 2. Telefondan silmə
      if (deleteFromDevice) {
        final file = File(item.path);
        if (file.existsSync()) {
          try {
            await file.delete();
          } catch (_) {}
        }

        // Qalereyadan PhotoManager ilə silmə
        if (!item.id.startsWith('srv_')) {
          try {
            await import_pm.PhotoManager.editor.deleteWithIds([item.id]);
          } catch (_) {}
        }
      }

      // 3. Lokal verilənlər bazasından silmə
      await _queueRepo.removeItem(item.id);
      await _queueRepo.removeItemByHash(item.hash);

      await loadQueuedItems();
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Fayl silinərkən xəta: $e');
      return false;
    }
  }

  /// Çoxlu faylları eyni anda serverdən və/və ya telefondan silir
  Future<int> deleteBatchVaultItems(
    List<QueueItem> items, {
    bool deleteFromServer = true,
    bool deleteFromDevice = false,
  }) async {
    if (items.isEmpty) return 0;
    int deletedCount = 0;

    try {
      // 1. Serverdən toplu silmə sorğusu
      if (deleteFromServer) {
        final fileIds = items.where((e) => e.serverId != null).map((e) => e.serverId!).toList();
        final hashes = items.map((e) => e.hash).toSet().toList();

        try {
          await _dio.post(
            ApiEndpoints.deleteBatch,
            data: {
              if (fileIds.isNotEmpty) 'file_ids': fileIds,
              'hashes': hashes,
            },
          );
        } catch (_) {
          // Fallback: Tək-tək heşlə silmə
          for (final h in hashes) {
            try {
              await _dio.delete(ApiEndpoints.deleteFileByHash(h));
            } catch (_) {}
          }
        }
      }

      // 2. Cihazdan silmə
      final assetIdsToDelete = <String>[];
      for (final item in items) {
        if (deleteFromDevice) {
          final file = File(item.path);
          if (file.existsSync()) {
            try {
              await file.delete();
            } catch (_) {}
          }
          if (!item.id.startsWith('srv_')) {
            assetIdsToDelete.add(item.id);
          }
        }

        // 3. Lokal bazadan sil
        await _queueRepo.removeItem(item.id);
        await _queueRepo.removeItemByHash(item.hash);
        deletedCount++;
      }

      if (deleteFromDevice && assetIdsToDelete.isNotEmpty) {
        try {
          await import_pm.PhotoManager.editor.deleteWithIds(assetIdsToDelete);
        } catch (_) {}
      }

      await loadQueuedItems();
      return deletedCount;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Toplu silmə xətası: $e');
      await loadQueuedItems();
      return deletedCount;
    }
  }

  Future<void> cancelSync() async {
    _cancelRequested = true;
    state = state.copyWith(
      isSyncing: false,
      speedBytesPerSec: 0,
      speedFormatted: '0 KB/s',
      etaFormatted: '',
      errorMessage: 'Sinxronizasiya dayandırıldı',
    );
  }

  String _formatSpeed(double bytesPerSec) {
    if (bytesPerSec <= 0) return '0 KB/s';
    if (bytesPerSec < 1024 * 1024) {
      final kb = bytesPerSec / 1024;
      return '${kb.toStringAsFixed(1)} KB/s';
    } else {
      final mb = bytesPerSec / (1024 * 1024);
      return '${mb.toStringAsFixed(2)} MB/s';
    }
  }

  String _formatEta(double remainingBytes, double speedBytesPerSec) {
    if (speedBytesPerSec <= 0 || remainingBytes <= 0) return '';
    final seconds = (remainingBytes / speedBytesPerSec).round();
    if (seconds < 60) {
      return '~$seconds san';
    } else {
      final mins = seconds ~/ 60;
      final remainingSecs = seconds % 60;
      return '~$mins dəq ${remainingSecs > 0 ? "$remainingSecs san" : ""}';
    }
  }

  Future<void> syncVaultQueue() async {
    if (state.isSyncing) return;
    _cancelRequested = false;

    await loadQueuedItems();
    final pendingItems = state.items.where((e) => e.item.status == QueueStatus.upload).toList();

    if (pendingItems.isEmpty) {
      state = state.copyWith(
        isSyncing: false,
        successMessage: 'Bütün seçilmiş şəkil və videolar artıq serverdə mövcuddur',
        errorMessage: null,
      );
      return;
    }

    state = state.copyWith(
      isSyncing: true,
      completedCount: 0,
      failedCount: 0,
      uploadedBytes: 0,
      totalProgress: 0.0,
      speedBytesPerSec: 0,
      speedFormatted: 'Yoxlanılır...',
      etaFormatted: 'Hesablanır...',
      errorMessage: null,
      successMessage: null,
    );

    try {
      // 1. Ağıllı Heş Deduplikasiyası: Serverdə artıq olan faylları dərhal sinxronlaşdır
      final hashes = pendingItems.map((e) => e.item.hash).toSet().toList();
      Set<String> existingHashes = {};

      try {
        final checkResponse = await _dio.post(
          ApiEndpoints.checkHashes,
          data: {'hashes': hashes},
        );
        if (checkResponse.statusCode == 200 && checkResponse.data is Map) {
          final list = (checkResponse.data['existing_hashes'] as List<dynamic>?) ?? [];
          existingHashes = list.map((e) => e.toString()).toSet();
        }
      } catch (_) {}

      int completed = 0;
      int failed = 0;
      int globalUploadedBytes = 0;

      final updatedItems = List<UploadItemProgress>.from(state.items);

      for (int i = 0; i < updatedItems.length; i++) {
        if (_cancelRequested) break;

        final currentItemProgress = updatedItems[i];
        final item = currentItemProgress.item;

        // Əgər artıq əvvəlcədən sinxronlaşdırılıbsa toxunma
        if (item.status == QueueStatus.synced) {
          continue;
        }

        final fileName = item.path.split('/').last;

        // Əgər serverdə artıq mövcuddursa, bayt yükləmədən birbaşa sinxron qeyd et
        if (existingHashes.contains(item.hash)) {
          await _queueRepo.markAsSynced(item.id);
          await _queueRepo.markHashAsSynced(item.hash);
          final updatedQueueItem = QueueItem(
            id: item.id,
            path: item.path,
            hash: item.hash,
            status: QueueStatus.synced,
            albumTag: item.albumTag,
            addedAt: item.addedAt,
            serverId: item.serverId,
          );
          completed++;
          final file = File(item.path);
          if (file.existsSync()) {
            globalUploadedBytes += file.lengthSync();
          }
          updatedItems[i] = currentItemProgress.copyWith(
            item: updatedQueueItem,
            status: UploadItemState.completed,
            progress: 1.0,
          );
          state = state.copyWith(
            completedCount: completed,
            uploadedBytes: globalUploadedBytes,
            items: List.from(updatedItems),
            totalProgress: state.totalBytes > 0 ? (globalUploadedBytes / state.totalBytes).clamp(0.0, 1.0) : 1.0,
          );
          continue;
        }

        // Əks halda serverə yüklə
        updatedItems[i] = currentItemProgress.copyWith(status: UploadItemState.uploading);
        state = state.copyWith(
          currentItemName: fileName,
          items: List.from(updatedItems),
        );

        int lastSentTime = DateTime.now().millisecondsSinceEpoch;
        int lastSentBytes = 0;

        final errorMsg = await _uploadSingleMedia(
          item,
          onProgress: (sent, total) {
            final now = DateTime.now().millisecondsSinceEpoch;
            final timeDeltaMs = now - lastSentTime;

            if (timeDeltaMs > 300) {
              final bytesDelta = sent - lastSentBytes;
              final currentSpeed = (bytesDelta / (timeDeltaMs / 1000.0));

              final currentGlobalBytes = globalUploadedBytes + sent;
              final remainingBytes = (state.totalBytes - currentGlobalBytes).clamp(0, state.totalBytes).toDouble();

              state = state.copyWith(
                uploadedBytes: currentGlobalBytes,
                speedBytesPerSec: currentSpeed,
                speedFormatted: _formatSpeed(currentSpeed),
                etaFormatted: _formatEta(remainingBytes, currentSpeed),
                totalProgress: state.totalBytes > 0 ? (currentGlobalBytes / state.totalBytes).clamp(0.0, 1.0) : (sent / total),
              );

              lastSentTime = now;
              lastSentBytes = sent;
            }

            final itemRatio = total > 0 ? sent / total : 0.0;
            updatedItems[i] = updatedItems[i].copyWith(
              progress: itemRatio,
              bytesSent: sent,
              totalBytes: total,
            );
          },
        );

        if (errorMsg == null) {
          await _queueRepo.markAsSynced(item.id);
          await _queueRepo.markHashAsSynced(item.hash);
          final updatedQueueItem = QueueItem(
            id: item.id,
            path: item.path,
            hash: item.hash,
            status: QueueStatus.synced,
            albumTag: item.albumTag,
            addedAt: item.addedAt,
            serverId: item.serverId,
          );
          completed++;
          final file = File(item.path);
          if (file.existsSync()) {
            globalUploadedBytes += file.lengthSync();
          }
          updatedItems[i] = updatedItems[i].copyWith(
            item: updatedQueueItem,
            status: UploadItemState.completed,
            progress: 1.0,
          );
        } else {
          failed++;
          updatedItems[i] = updatedItems[i].copyWith(
            status: UploadItemState.failed,
            error: errorMsg,
          );
        }

        state = state.copyWith(
          completedCount: completed,
          failedCount: failed,
          items: List.from(updatedItems),
          totalProgress: state.totalBytes > 0 ? (globalUploadedBytes / state.totalBytes).clamp(0.0, 1.0) : 1.0,
        );
      }

      String? finalSuccessMsg;
      String? finalErrorMsg;

      if (failed > 0 && completed == 0) {
        finalErrorMsg = 'Yedəkləmə uğursuz oldu ($failed fayl yüklənmədi)';
      } else if (failed > 0 && completed > 0) {
        finalSuccessMsg = 'Yedəkləmə qismən tamamlandı ($completed uğurlu, $failed xəta)';
      } else if (completed > 0) {
        finalSuccessMsg = 'Bütün seçilmiş fayllar ($completed) uğurla arxivləndi ✅';
      } else {
        finalSuccessMsg = 'Yedəklənəcək yeni fayl tapılmadı';
      }

      state = state.copyWith(
        isSyncing: false,
        currentItemName: null,
        speedBytesPerSec: 0,
        speedFormatted: '0 KB/s',
        etaFormatted: '',
        successMessage: finalSuccessMsg,
        errorMessage: finalErrorMsg,
      );
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        speedBytesPerSec: 0,
        speedFormatted: '0 KB/s',
        etaFormatted: '',
        errorMessage: 'Sinxronizasiya xətası: $e',
      );
    }
  }

  Future<String?> _uploadSingleMedia(
    QueueItem item, {
    required Function(int sent, int total) onProgress,
  }) async {
    try {
      File file = File(item.path);
      if (!await file.exists()) {
        try {
          final entity = await import_pm.AssetEntity.fromId(item.id);
          if (entity != null) {
            final newFile = await entity.originFile ?? await entity.file;
            if (newFile != null && await newFile.exists()) {
              file = newFile;
              await _queueRepo.addItem(QueueItem(
                id: item.id,
                path: newFile.path,
                hash: item.hash,
                status: item.status,
                albumTag: item.albumTag,
                addedAt: item.addedAt,
                serverId: item.serverId,
              ));
            }
          }
        } catch (_) {}
      }

      if (!await file.exists()) {
        await _queueRepo.removeItem(item.id);
        return 'Fayl telefonda tapılmadı';
      }

      return await _uploadDirect(item, file, onProgress);
    } catch (e) {
      return _formatErrorMessage(e);
    }
  }

  Future<String?> _uploadDirect(
    QueueItem item,
    File file,
    Function(int sent, int total) onProgress,
  ) async {
    try {
      final fileName = file.path.split('/').last;

      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path, filename: fileName),
        'album_tag': item.albumTag.isNotEmpty ? item.albumTag : 'default',
        'device_info': 'Mobile Client (Flutter)',
      });

      final response = await _dio.post(
        ApiEndpoints.upload,
        data: formData,
        onSendProgress: onProgress,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data is Map && response.data['file_id'] != null) {
          final serverId = response.data['file_id'] as int;
          await _queueRepo.markAsSynced(item.id, serverId: serverId);
          await _queueRepo.markHashAsSynced(item.hash, serverId: serverId);
        }
        return null;
      }
      return 'Server xətası: Status ${response.statusCode}';
    } catch (e) {
      return _formatErrorMessage(e);
    }
  }

  String _formatErrorMessage(dynamic error) {
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 401 || statusCode == 403) {
        return 'İcazə xətası (403): X-Auth-Token açarı yanlışdır';
      } else if (statusCode == 404) {
        return 'Serverdə endpoint tapılmadı (404)';
      } else if (statusCode == 413) {
        return 'Fayl ölçüsü server üçün çox böyükdür (413)';
      } else if (statusCode != null) {
        return 'Server xətası (Kod: $statusCode)';
      } else if (error.type == DioExceptionType.connectionTimeout ||
                 error.type == DioExceptionType.sendTimeout ||
                 error.type == DioExceptionType.receiveTimeout) {
        return 'Şəbəkə vaxt aşımı: Server cavab vermədi';
      } else if (error.type == DioExceptionType.connectionError) {
        return 'Serverə qoşulmaq mümkün olmadı';
      }
      return 'Bağlantı xətası: ${error.message}';
    }
    return 'Bilinməyən xəta: $error';
  }
}

final uploadNotifierProvider = StateNotifierProvider<UploadNotifier, UploadSyncState>((ref) {
  final dio = ref.watch(dioProvider);
  final repo = ref.watch(queueRepositoryProvider);
  return UploadNotifier(dio, repo);
});
