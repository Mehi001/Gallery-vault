import 'package:photo_manager/photo_manager.dart';

class PhotoItem {
  final AssetEntity entity;
  final String? albumName;

  PhotoItem({
    required this.entity,
    this.albumName,
  });

  String get id => entity.id;

  bool get isVideo => entity.type == AssetType.video;
  bool get isImage => entity.type == AssetType.image;

  DateTime get createDateTime => entity.createDateTime;

  String get formattedDuration {
    if (!isVideo) return '';
    final durationInSeconds = entity.duration;
    final minutes = (durationInSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (durationInSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get fileFormat {
    final title = entity.title ?? '';
    if (title.contains('.')) {
      return title.split('.').last.toUpperCase();
    }
    return isVideo ? 'MP4' : 'FOTO';
  }
}
