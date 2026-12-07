import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../models/video_models.dart';

/// 영상은 서버를 거치지 않고 서버가 발급한 서명 URL 로 저장소에 직접 올린다.
class VideoRepository {
  VideoRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  String _base(String groupRoomId) => '/group-rooms/$groupRoomId/videos';

  Future<VideoVault> list(String groupRoomId) async {
    final res = await _api.get<Map<String, dynamic>>(_base(groupRoomId));
    return VideoVault.fromJson(res.data!);
  }

  /// 예약 → 업로드 → 완료 확인. 업로드에 실패하거나 취소하면 예약을 지워 한도를 돌려놓는다.
  Future<void> upload(
    String groupRoomId, {
    required File file,
    required String title,
    required String contentType,
    required void Function(double progress) onProgress,
    CancelToken? cancelToken,
  }) async {
    final size = await file.length();
    final res = await _api.post<Map<String, dynamic>>(
      '${_base(groupRoomId)}/upload-url',
      body: {'title': title, 'contentType': contentType, 'sizeBytes': size},
    );
    final videoId = res.data!['videoId'] as int;

    try {
      // 인증 인터셉터가 없는 별도 Dio — 서명 URL 에 우리 토큰을 실으면 안 된다.
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 20))).put<void>(
        res.data!['uploadUrl'] as String,
        data: file.openRead(),
        options: Options(headers: {
          Headers.contentTypeHeader: res.data!['contentType'] as String,
          Headers.contentLengthHeader: size,
        }),
        onSendProgress: (sent, _) => onProgress(sent / size),
        cancelToken: cancelToken,
      );
      await _complete(groupRoomId, videoId);
    } catch (_) {
      try {
        await delete(groupRoomId, videoId);
      } catch (_) {
        // 지우지 못한 예약은 서버가 2시간 뒤 정리한다.
      }
      rethrow;
    }
  }

  /// 파일은 이미 올라갔으므로 일시적인 네트워크 오류로 버리지 않게 몇 번 더 시도한다.
  Future<void> _complete(String groupRoomId, int videoId) async {
    for (var attempt = 1;; attempt++) {
      try {
        await _api.post<void>('${_base(groupRoomId)}/$videoId/complete');
        return;
      } catch (_) {
        if (attempt >= 3) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt * 2));
      }
    }
  }

  Future<String> playUrl(String groupRoomId, int videoId) async {
    final res = await _api.get<Map<String, dynamic>>('${_base(groupRoomId)}/$videoId/play');
    return res.data!['url'] as String;
  }

  Future<void> delete(String groupRoomId, int videoId) async {
    await _api.delete<void>('${_base(groupRoomId)}/$videoId');
  }
}
