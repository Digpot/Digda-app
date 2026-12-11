import 'package:digda/widgets/winter/winter_decor.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/di.dart';
import '../../core/network/error_message.dart';
import '../../features/report/models/report_models.dart';
import '../../features/video/models/video_models.dart';
import '../../theme/colors.dart';
import '../../widgets/back_header.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/report_block_actions.dart';
import '../../widgets/ad_banner.dart';
import 'video_player_screen.dart';
import 'video_download_dialog.dart';
import 'video_upload_dialog.dart';

/// 우리 영상 보관함 — 그룹이 한 달에 올릴 수 있는 개수는 모찌 레벨로 정해진다.
class VideoVaultScreen extends StatefulWidget {
  const VideoVaultScreen({super.key, this.initialMonth});

  /// 처음 보여줄 달. 없거나 이번 달보다 뒤면 이번 달.
  final DateTime? initialMonth;

  @override
  State<VideoVaultScreen> createState() => _VideoVaultScreenState();
}

class _VideoVaultScreenState extends State<VideoVaultScreen> {
  VideoVault? _vault;
  String? _error;
  bool _picking = false;

  /// 보고 있는 달(yyyy-MM). null 이면 이번 달.
  String? _selectedMonth;

  String get _month {
    final current = _vault!.quota.month;
    final selected = _selectedMonth;
    return selected == null || selected.compareTo(current) > 0
        ? current
        : selected;
  }

  /// 지난달 보관함은 보기만 할 수 있다.
  bool get _isPastMonth => _month != _vault!.quota.month;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialMonth;
    if (initial != null) _selectedMonth = _monthKey(initial);
    _load();
  }

  Future<void> _load() async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) {
      setState(() => _error = '그룹방 정보를 불러올 수 없어요');
      return;
    }
    try {
      await Di.videoRepository.recoverInterrupted();
    } catch (_) {
      // 정리에 실패해도 목록은 보여준다.
    }
    try {
      final vault = await Di.videoRepository.list(groupId);
      if (!mounted) return;
      setState(() {
        _vault = vault;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorMessageOf(e));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showError(String message, {String title = '영상을 올릴 수 없어요'}) {
    if (!mounted) return;
    showErrorPopup(context, title: title, message: message);
  }

  Future<void> _pickAndUpload() async {
    final groupId = Di.activeGroup.groupRoomId;
    final quota = _vault?.quota;
    if (groupId == null || quota == null || _picking || _isPastMonth) return;
    if (quota.isFull) {
      _showError('이번 달에는 영상을 ${quota.limit}개까지 올릴 수 있어요.\n다음 달에 다시 올려주세요.',
          title: '이번 달 한도를 다 채웠어요');
      return;
    }

    _picking = true;
    try {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked == null || !mounted) return;

      final contentType = videoContentTypeOf(picked.path);
      if (contentType == null) {
        _showError('MP4 또는 MOV 형식의 영상만 올릴 수 있어요.', title: '지원하지 않는 형식이에요');
        return;
      }
      final file = File(picked.path);
      final size = await file.length();
      if (size > quota.maxSizeBytes) {
        _showError(
            '영상은 ${quota.maxSizeMb}MB 이하만 올릴 수 있어요.\n선택한 영상은 ${_sizeText(size)} 예요.',
            title: '영상 용량이 너무 커요');
        return;
      }
      final title = await _askTitle(size);
      if (title == null || !mounted) return;

      final result = await showVideoUploadDialog(
        context,
        upload: (cancelToken, onProgress) => Di.videoRepository.upload(
          groupId,
          file: file,
          title: title,
          contentType: contentType,
          cancelToken: cancelToken,
          onProgress: onProgress,
        ),
      );
      if (!mounted) return;
      switch (result) {
        case VideoUploadDone():
          _toast('영상을 올렸어요');
        case VideoUploadCancelled():
          _toast('업로드를 취소했어요');
        case VideoUploadFailed(:final error):
          _showError(
            errorMessageOf(error, fallback: '네트워크 상태를 확인하고 다시 시도해주세요.'),
            title: '업로드에 실패했어요',
          );
        case null:
          _showError('업로드가 중간에 멈췄어요. 다시 시도해주세요.', title: '업로드가 중단됐어요');
      }
      await _load();
    } catch (e) {
      _showError(errorMessageOf(e, fallback: '영상을 불러오지 못했어요'));
    } finally {
      _picking = false;
    }
  }

  Future<String?> _askTitle(int size) {
    var title = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('영상 올리기 (${_sizeText(size)})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              maxLength: 60,
              onChanged: (v) => title = v,
              decoration: const InputDecoration(hintText: '제목 (선택)'),
            ),
            const Text(
              '용량이 크면 Wi-Fi 를 권장해요. 다 올라갈 때까지 다른 화면은 쓸 수 없어요.',
              style: TextStyle(fontSize: 12, color: AppColors.gray500),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(
              onPressed: () => Navigator.pop(context, title),
              child: const Text('올리기')),
        ],
      ),
    );
  }

  Future<bool> _confirm(String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('아니요')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action)),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _play(GroupVideo video) async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) return;
    try {
      final url = await Di.videoRepository.playUrl(groupId, video.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (ctx) => VideoPlayerScreen(
            url: url,
            title: _titleOf(video),
            onDownload: () => _download(ctx, video),
          ),
        ),
      );
    } catch (e) {
      _showError(errorMessageOf(e), title: '영상을 재생할 수 없어요');
    }
  }

  Future<void> _download(BuildContext ctx, GroupVideo video) {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) return Future.value();
    return downloadVideoWithDialog(
      ctx,
      urlProvider: () => Di.videoRepository.playUrl(groupId, video.id),
      fileName: 'digda_video_${video.id}.mp4',
    );
  }

  Future<void> _onMenu(String action, GroupVideo video) async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) return;
    switch (action) {
      case 'download':
        await _download(context, video);
        return;
      case 'delete':
        final message = video.uploadMonth == _vault?.quota.month
            ? '이 영상을 삭제할까요? 되돌릴 수 없어요.'
            : '지난달 영상은 삭제하면 다시 올릴 수 없어요. 삭제할까요?';
        if (!await _confirm(message, '삭제')) return;
        try {
          await Di.videoRepository.delete(groupId, video.id);
        } catch (e) {
          _showError(errorMessageOf(e), title: '삭제하지 못했어요');
        }
      case 'report':
        if (!mounted) return;
        await showReportSheet(
          context,
          targetType: ReportTargetType.user,
          targetId: video.uploaderId,
          groupRoomId: groupId,
        );
      case 'block':
        if (!mounted) return;
        await confirmBlockUser(
          context,
          userId: video.uploaderId,
          userName: video.uploaderName ?? '알 수 없음',
        );
    }
    if (mounted) await _load();
  }

  static String _titleOf(GroupVideo video) => video.title.isEmpty
      ? DateFormat('M월 d일의 영상').format(video.createdAt)
      : video.title;

  static String _sizeText(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';

  static String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';

  static DateTime _monthDate(String key) => DateTime.parse('$key-01');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            const BackHeader(title: '우리 영상 보관함'),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
      floatingActionButton: _vault == null || _isPastMonth
          ? null
          : SantaHatOn(
              child: FloatingActionButton.extended(
              onPressed: _pickAndUpload,
              backgroundColor:
                  _vault!.quota.isFull ? AppColors.gray400 : AppColors.primary,
              foregroundColor: AppColors.white,
              icon: const Icon(Icons.video_call_outlined),
              label: const Text('영상 올리기'),
            )),
    );
  }

  Widget _buildBody() {
    final vault = _vault;
    if (vault == null) {
      if (_error == null) {
        return const Center(
            child: CircularProgressIndicator(color: AppColors.primary));
      }
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _load, child: const Text('다시 시도')),
          ],
        ),
      );
    }
    final videos = vault.videos.where((v) => v.uploadMonth == _month).toList();
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          _buildMonthSwitcher(vault),
          _isPastMonth
              ? _buildPastNotice(videos.length)
              : _buildQuota(vault.quota),
          if (videos.isEmpty) _buildEmpty(),
          ...videos.map(_buildItem),
          const AdBanner(padding: EdgeInsets.only(top: 8)),
        ],
      ),
    );
  }

  Widget _buildMonthSwitcher(VideoVault vault) {
    final month = _month;
    final date = _monthDate(month);
    final hasOlder =
        vault.videos.any((v) => v.uploadMonth.compareTo(month) < 0);

    void move(int delta) => setState(
          () => _selectedMonth =
              _monthKey(DateTime(date.year, date.month + delta)),
        );

    Widget arrow(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          visualDensity: VisualDensity.compact,
          color: AppColors.gray900,
          disabledColor: AppColors.gray200,
          icon: Icon(icon),
        );

    return Center(
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: AppColors.gray50,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            arrow('이전 달', Icons.chevron_left_rounded,
                hasOlder ? () => move(-1) : null),
            SizedBox(
              width: 112,
              child: Text(
                '${date.year}년 ${date.month}월',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.gray900),
              ),
            ),
            arrow('다음 달', Icons.chevron_right_rounded,
                _isPastMonth ? () => move(1) : null),
          ],
        ),
      ),
    );
  }

  Widget _buildPastNotice(int count) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
                color: AppColors.white, shape: BoxShape.circle),
            child: const Icon(Icons.lock_outline_rounded,
                size: 22, color: AppColors.gray600),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_monthDate(_month).month}월 영상 $count개',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppColors.gray900),
                ),
                const SizedBox(height: 4),
                const Text(
                  '지난달에는 더 올릴 수 없어요.\n영상은 계속 볼 수 있어요.',
                  style: TextStyle(
                      fontSize: 12, height: 1.5, color: AppColors.gray600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 이번 달 한도 — 한 칸이 영상 하나.
  Widget _buildQuota(VideoQuota quota) {
    final left = (quota.limit - quota.used).clamp(0, quota.limit);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.heroGradient,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  left == 0 ? '이번 달은 다 채웠어요' : '$left개 더 담을 수 있어요',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 19,
                      color: AppColors.white),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '모찌 Lv.${quota.mochiLevel}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildSlots(quota),
          const SizedBox(height: 12),
          Text(
            [
              '이번 달 ${quota.used} / ${quota.limit}개',
              if (quota.nextLevel != null)
                'Lv.${quota.nextLevel}부터 월 ${quota.nextLimit}개',
            ].join(' · '),
            style: const TextStyle(fontSize: 13, color: AppColors.white),
          ),
          const SizedBox(height: 4),
          Text(
            '파일당 최대 ${quota.maxSizeMb}MB\n남은 개수는 다음 달로 넘어가지 않아요',
            style: TextStyle(
                fontSize: 11, color: AppColors.white.withValues(alpha: 0.78)),
          ),
        ],
      ),
    );
  }

  Widget _buildSlots(VideoQuota quota) {
    final track = AppColors.white.withValues(alpha: 0.28);
    // 칸이 너무 잘게 쪼개지면 하나의 막대로 보여준다.
    if (quota.limit < 1 || quota.limit > 10) {
      return LinearProgressIndicator(
        value: quota.limit < 1
            ? 1
            : (quota.used / quota.limit).clamp(0, 1).toDouble(),
        color: AppColors.white,
        backgroundColor: track,
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
      );
    }
    return Row(
      children: [
        for (var i = 0; i < quota.limit; i++)
          Expanded(
            child: Container(
              height: 8,
              margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
              decoration: BoxDecoration(
                color: i < quota.used ? AppColors.white : track,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmpty() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
                color: AppColors.gray50, shape: BoxShape.circle),
            child: const Icon(Icons.movie_creation_outlined,
                size: 34, color: AppColors.gray400),
          ),
          const SizedBox(height: 14),
          Text(
            _isPastMonth ? '이 달에 남긴 영상이 없어요' : '이번 달 영상이 아직 없어요\n함께한 순간을 남겨보세요',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.gray500, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(GroupVideo video) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.gray900.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          onTap: () => _play(video),
          contentPadding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
          minLeadingWidth: 0,
          leading: _Thumb(seed: video.id),
          title: Text(
            _titleOf(video),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppColors.gray900),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${video.uploaderName ?? '알 수 없음'} · '
              '${DateFormat('M월 d일').format(video.createdAt)} · ${_sizeText(video.sizeBytes)}',
              style: const TextStyle(fontSize: 12, color: AppColors.gray500),
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '갤러리에 저장',
                visualDensity: VisualDensity.compact,
                onPressed: () => _download(context, video),
                icon: const Icon(Icons.download_rounded,
                    color: AppColors.gray600, size: 22),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: AppColors.gray400),
                onSelected: (action) => _onMenu(action, video),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                      value: 'download', child: Text('갤러리에 저장')),
                  if (video.deletable)
                    const PopupMenuItem(value: 'delete', child: Text('삭제')),
                  if (!video.mine)
                    const PopupMenuItem(value: 'report', child: Text('신고')),
                  if (!video.mine)
                    const PopupMenuItem(
                        value: 'block', child: Text('올린 사람 차단')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 영상 목록 썸네일 — 서버가 썸네일을 주지 않아 영상마다 다른 색 그라데이션으로 구분한다.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.seed});

  final int seed;

  static const _palettes = [
    [Color(0xFF1F5C46), Color(0xFF2F8F5B)],
    [Color(0xFFE4616A), Color(0xFF9E2740)],
    [Color(0xFF3B5BDB), Color(0xFF7048E8)],
    [Color(0xFFF08C00), Color(0xFFE8590C)],
    [Color(0xFF0C8599), Color(0xFF1971C2)],
  ];

  @override
  Widget build(BuildContext context) {
    final colors = _palettes[seed % _palettes.length];
    return Container(
      width: 84,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.white.withValues(alpha: 0.25),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.play_arrow_rounded,
            color: AppColors.white, size: 22),
      ),
    );
  }
}
