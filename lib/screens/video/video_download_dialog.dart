import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/network/error_message.dart';
import '../../features/video/data/video_downloader.dart';
import '../../theme/colors.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/ad_banner.dart';

/// 영상을 갤러리로 내려받는 동안 진행률과 배너 광고를 보여 주는 창.
/// 끝나면 SnackBar 로 결과를 알린다.
Future<void> downloadVideoWithDialog(
  BuildContext context, {
  required Future<String> Function() urlProvider,
  required String fileName,
}) async {
  final result = await showDialog<_DownloadOutcome>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _VideoDownloadDialog(urlProvider: urlProvider, fileName: fileName),
  );
  if (result == null || !context.mounted) return;
  if (result.failed) {
    await showErrorPopup(context,
        title: '영상을 저장하지 못했어요', message: result.message);
  } else {
    showAppSnackBar(context, result.message);
  }
}

class _DownloadOutcome {
  const _DownloadOutcome(this.message, {this.failed = false});

  final String message;
  final bool failed;
}

class _VideoDownloadDialog extends StatefulWidget {
  const _VideoDownloadDialog(
      {required this.urlProvider, required this.fileName});

  final Future<String> Function() urlProvider;
  final String fileName;

  @override
  State<_VideoDownloadDialog> createState() => _VideoDownloadDialogState();
}

class _VideoDownloadDialogState extends State<_VideoDownloadDialog> {
  final _cancelToken = CancelToken();
  double _progress = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    if (!_finished) _cancelToken.cancel();
    super.dispose();
  }

  Future<void> _run() async {
    _DownloadOutcome outcome;
    try {
      final url = await widget.urlProvider();
      await const VideoDownloader().saveToGallery(
        url,
        fileName: widget.fileName,
        cancelToken: _cancelToken,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p.clamp(0, 1).toDouble());
        },
      );
      outcome =
          const _DownloadOutcome('갤러리의 "${VideoDownloader.album}" 앨범에 저장했어요');
    } catch (e) {
      if (_cancelToken.isCancelled) {
        outcome = const _DownloadOutcome('저장을 취소했어요');
      } else if (e is VideoDownloadException && e.isPermissionDenied) {
        outcome = const _DownloadOutcome(
            '사진 보관함 접근을 허용해야 저장할 수 있어요.\n설정에서 권한을 켜주세요.',
            failed: true);
      } else {
        outcome = _DownloadOutcome(
            errorMessageOf(e, fallback: '네트워크 상태를 확인하고 다시 시도해주세요.'),
            failed: true);
      }
    }
    _finished = true;
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null) Navigator.of(context).removeRoute(route, outcome);
  }

  @override
  Widget build(BuildContext context) {
    final percent = (_progress * 100).floor();
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppColors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '영상을 저장하는 중',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: AppColors.gray900),
              ),
              const SizedBox(height: 4),
              Text(
                '$percent%',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 32,
                    color: AppColors.primary),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _progress <= 0 ? null : _progress,
                  minHeight: 10,
                  color: AppColors.primary,
                  backgroundColor: AppColors.gray50,
                ),
              ),
              const SizedBox(height: 14),
              const AdBanner(padding: EdgeInsets.zero),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.gray600),
                onPressed: () => setState(_cancelToken.cancel),
                child: const Text('취소'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
