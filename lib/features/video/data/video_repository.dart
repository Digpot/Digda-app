import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/video_models.dart';

/// 영상은 서버를 거치지 않고 서버가 발급한 서명 URL 로 저장소에 직접 올린다.
class VideoRepository {
  VideoRepository({required ApiClient apiClient, PendingUploadStore? pendingStore})
      : _api = apiClient,
        _pending = pendingStore ?? const PendingUploadStore();

  final ApiClient _api;
  final PendingUploadStore _pending;

  bool _isUploading = false;

  /// 업로드 중에는 알림 탭 등으로 화면이 바뀌지 않게 하는 데 쓴다.
  bool get isUploading => _isUploading;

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
    _isUploading = true;
    try {
      await _upload(groupRoomId, file, title, contentType, onProgress, cancelToken);
    } finally {
      _isUploading = false;
    }
  }

  Future<void> _upload(
    String groupRoomId,
    File file,
    String title,
    String contentType,
    void Function(double progress) onProgress,
    CancelToken? cancelToken,
  ) async {
    final size = await file.length();
    final res = await _api.post<Map<String, dynamic>>(
      '${_base(groupRoomId)}/upload-url',
      body: {'title': title, 'contentType': contentType, 'sizeBytes': size},
    );
    final videoId = res.data!['videoId'] as int;
    // 업로드 도중 앱이 꺼지면 다음에 [recoverInterrupted] 가 이 기록으로 정리한다.
    await _pending.write('$groupRoomId:$videoId');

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
      await _pending.write(null);
    } catch (_) {
      try {
        await delete(groupRoomId, videoId);
        await _pending.write(null);
      } catch (_) {
        // 기록을 남겨 두고 다음에 다시 정리한다. 그래도 남으면 서버가 2시간 뒤 지운다.
      }
      rethrow;
    }
  }

  /// 앱 종료 등으로 끝맺지 못한 업로드를 정리한다.
  /// 파일이 다 올라갔으면 완료 처리하고, 아니면 예약을 지워 한도를 돌려놓는다.
  Future<void> recoverInterrupted() async {
    if (_isUploading) return;
    final saved = await _pending.read();
    if (saved == null) return;
    final parts = saved.split(':');
    final videoId = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (videoId != null) {
      try {
        await _api.post<void>('${_base(parts[0])}/$videoId/complete');
      } catch (e) {
        if (_isTemporary(e)) return;
        try {
          await delete(parts[0], videoId);
        } catch (e) {
          if (_isTemporary(e)) return;
        }
      }
    }
    await _pending.write(null);
  }

  /// 서버의 답을 못 받았거나 잠깐의 오류라 나중에 다시 해볼 만한 실패.
  static bool _isTemporary(Object e) {
    final error = e is DioException ? e.error : e;
    if (error is! ApiException) return true;
    return error.statusCode == 401 || error.statusCode >= 500 || error.statusCode < 0;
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

/// 진행 중인 업로드 하나를 기기에 적어 둔다. 저장소 오류가 업로드를 막지는 않는다.
class PendingUploadStore {
  const PendingUploadStore();

  static const _key = 'digda.pendingVideoUpload';
  static const _storage = FlutterSecureStorage();

  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String? value) async {
    try {
      await _storage.write(key: _key, value: value);
    } catch (_) {}
  }
}
