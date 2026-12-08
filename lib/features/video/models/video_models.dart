/// 그룹 영상 보관함 모델. 서버 `/group-rooms/{id}/videos` 응답과 맞춘다.
class VideoQuota {
  const VideoQuota({
    required this.used,
    required this.limit,
    required this.mochiLevel,
    required this.maxSizeBytes,
    required this.month,
    this.nextLevel,
    this.nextLimit,
  });

  final int used;
  final int limit;
  final int mochiLevel;
  final int maxSizeBytes;

  /// 서버가 보는 이번 달(KST, yyyy-MM). 휴대폰 시계는 믿지 않는다.
  final String month;
  final int? nextLevel;
  final int? nextLimit;

  bool get isFull => used >= limit;
  int get maxSizeMb => maxSizeBytes ~/ (1024 * 1024);

  factory VideoQuota.fromJson(Map<String, dynamic> json) => VideoQuota(
        used: json['used'] as int,
        limit: json['limit'] as int,
        mochiLevel: json['mochiLevel'] as int,
        maxSizeBytes: (json['maxSizeBytes'] as num).toInt(),
        month: json['month'] as String,
        nextLevel: json['nextLevel'] as int?,
        nextLimit: json['nextLimit'] as int?,
      );
}

class GroupVideo {
  const GroupVideo({
    required this.id,
    required this.title,
    required this.sizeBytes,
    required this.createdAt,
    required this.uploadMonth,
    required this.uploaderId,
    required this.uploaderName,
    required this.mine,
    required this.deletable,
  });

  final int id;
  final String title;
  final int sizeBytes;
  final DateTime createdAt;

  /// 어느 달 보관함에 속하는지(yyyy-MM).
  final String uploadMonth;
  final String uploaderId;
  final String? uploaderName;
  final bool mine;
  final bool deletable;

  factory GroupVideo.fromJson(Map<String, dynamic> json) => GroupVideo(
        id: json['videoId'] as int,
        title: json['title'] as String? ?? '',
        sizeBytes: (json['sizeBytes'] as num).toInt(),
        createdAt: DateTime.parse(json['createdAt'] as String),
        uploadMonth: json['uploadMonth'] as String,
        uploaderId: json['uploaderId'] as String,
        uploaderName: json['uploaderName'] as String?,
        mine: json['mine'] as bool,
        deletable: json['deletable'] as bool,
      );
}

class VideoVault {
  const VideoVault({required this.quota, required this.videos});

  final VideoQuota quota;
  final List<GroupVideo> videos;

  factory VideoVault.fromJson(Map<String, dynamic> json) => VideoVault(
        quota: VideoQuota.fromJson(json['quota'] as Map<String, dynamic>),
        videos: (json['videos'] as List<dynamic>)
            .map((e) => GroupVideo.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// 확장자로 업로드 Content-Type 을 정한다. 지원하지 않으면 null.
String? videoContentTypeOf(String path) {
  final lower = path.toLowerCase();
  if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) return 'video/mp4';
  if (lower.endsWith('.mov')) return 'video/quicktime';
  return null;
}
