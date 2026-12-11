import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../theme/colors.dart';
import '../../widgets/ad_banner.dart';

sealed class VideoUploadResult {
  const VideoUploadResult();
}

class VideoUploadDone extends VideoUploadResult {
  const VideoUploadDone();
}

class VideoUploadCancelled extends VideoUploadResult {
  const VideoUploadCancelled();
}

class VideoUploadFailed extends VideoUploadResult {
  const VideoUploadFailed(this.error);

  final Object error;
}

typedef VideoUploadTask = Future<void> Function(
  CancelToken cancelToken,
  void Function(double progress) onProgress,
);

/// 업로드하는 동안 앱 전체를 막는 진행 창. 바깥 터치·뒤로가기로는 닫히지 않는다.
Future<VideoUploadResult?> showVideoUploadDialog(
  BuildContext context, {
  required VideoUploadTask upload,
}) {
  return showDialog<VideoUploadResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _VideoUploadDialog(upload: upload),
  );
}

class _VideoUploadDialog extends StatefulWidget {
  const _VideoUploadDialog({required this.upload});

  final VideoUploadTask upload;

  @override
  State<_VideoUploadDialog> createState() => _VideoUploadDialogState();
}

class _VideoUploadDialogState extends State<_VideoUploadDialog> {
  final _cancelToken = CancelToken();
  double _progress = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
    _run();
  }

  @override
  void dispose() {
    if (!_finished) _cancelToken.cancel();
    _keepAwake(false);
    super.dispose();
  }

  /// 화면이 자동으로 꺼지면 업로드가 끊기므로 올리는 동안 켜 둔다.
  void _keepAwake(bool on) {
    unawaited(WakelockPlus.toggle(enable: on).catchError((_) {}));
  }

  Future<void> _run() async {
    VideoUploadResult result;
    try {
      await widget.upload(_cancelToken, (p) {
        if (mounted) setState(() => _progress = p.clamp(0, 1).toDouble());
      });
      result = const VideoUploadDone();
    } catch (e) {
      result = _cancelToken.isCancelled
          ? const VideoUploadCancelled()
          : VideoUploadFailed(e);
    }
    _finished = true;
    if (!mounted) return;
    // 위에 다른 창이 떠 있어도 이 창만 닫는다.
    final route = ModalRoute.of(context);
    if (route != null) Navigator.of(context).removeRoute(route, result);
  }

  @override
  Widget build(BuildContext context) {
    // 다 보낸 뒤에는 서버 확인만 남아 취소할 수 없다.
    final finishing = _progress >= 1;
    final cancelling = _cancelToken.isCancelled;
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 132,
                height: 132,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: finishing || cancelling ? null : _progress,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      color: AppColors.primary,
                      backgroundColor: AppColors.gray50,
                    ),
                    Center(
                      child: Text(
                        '${(_progress * 100).floor()}%',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 28,
                            color: AppColors.gray900),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                cancelling
                    ? '취소하는 중'
                    : finishing
                        ? '거의 다 됐어요'
                        : '영상을 올리는 중',
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: AppColors.gray900),
              ),
              const SizedBox(height: 8),
              const Text(
                '화면을 벗어나지 말고 기다려 주세요.\n앱을 끄면 업로드가 취소돼요.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12, height: 1.6, color: AppColors.gray500),
              ),
              const SizedBox(height: 10),
              const AdBanner(padding: EdgeInsets.zero),
              const SizedBox(height: 4),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.gray600),
                onPressed: finishing || cancelling
                    ? null
                    : () => setState(_cancelToken.cancel),
                child: const Text('업로드 취소'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
