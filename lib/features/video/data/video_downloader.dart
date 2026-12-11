import 'dart:io';

import 'package:dio/dio.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

/// 영상 보관함의 영상을 내려받아 기기 갤러리(앨범 "디그다")에 저장한다.
///
/// [url] 은 서버가 내려 준 임시 재생 주소다. 인증 헤더가 필요 없으므로
/// 앱 API 클라이언트가 아닌 별도 Dio 로 받는다.
class VideoDownloader {
  const VideoDownloader();

  static const album = '디그다';

  /// 갤러리 저장 권한이 없고 사용자가 거절했을 때 던진다.
  static const permissionDenied = 'permission-denied';

  Future<void> saveToGallery(
    String url, {
    required String fileName,
    CancelToken? cancelToken,
    void Function(double progress)? onProgress,
  }) async {
    if (!await Gal.hasPermission(toAlbum: true)) {
      if (!await Gal.requestPermission(toAlbum: true)) {
        throw const VideoDownloadException(permissionDenied);
      }
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    try {
      await Dio().download(
        url,
        file.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) onProgress?.call(received / total);
        },
      );
      await Gal.putVideo(file.path, album: album);
    } finally {
      if (await file.exists()) await file.delete();
    }
  }
}

class VideoDownloadException implements Exception {
  const VideoDownloadException(this.code);

  final String code;

  bool get isPermissionDenied => code == VideoDownloader.permissionDenied;

  @override
  String toString() => 'VideoDownloadException($code)';
}
