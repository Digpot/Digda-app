import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/di.dart';
import '../../core/network/error_message.dart';
import '../../features/report/models/report_models.dart';
import '../../features/video/models/video_models.dart';
import '../../theme/colors.dart';
import '../../widgets/back_header.dart';
import '../../widgets/report_block_actions.dart';
import 'video_player_screen.dart';

/// 우리 영상 보관함 — 그룹이 한 달에 올릴 수 있는 개수는 모찌 레벨로 정해진다.
class VideoVaultScreen extends StatefulWidget {
  const VideoVaultScreen({super.key});

  @override
  State<VideoVaultScreen> createState() => _VideoVaultScreenState();
}

class _VideoVaultScreenState extends State<VideoVaultScreen> {
  VideoVault? _vault;
  String? _error;
  double? _progress;
  CancelToken? _cancelToken;

  bool get _uploading => _progress != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) {
      setState(() => _error = '그룹방 정보를 불러올 수 없어요');
      return;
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickAndUpload() async {
    final groupId = Di.activeGroup.groupRoomId;
    final quota = _vault?.quota;
    if (groupId == null || quota == null || _uploading) return;
    if (quota.isFull) {
      _toast('이번 달에는 더 올릴 수 없어요 (${quota.limit}개)');
      return;
    }

    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    final contentType = videoContentTypeOf(picked.path);
    if (contentType == null) {
      _toast('MP4 또는 MOV 영상만 올릴 수 있어요');
      return;
    }
    final file = File(picked.path);
    final size = await file.length();
    if (size > quota.maxSizeBytes) {
      _toast('영상은 ${quota.maxSizeMb}MB 이하만 올릴 수 있어요');
      return;
    }
    final title = await _askTitle(size);
    if (title == null || !mounted) return;

    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    setState(() => _progress = 0);
    try {
      await Di.videoRepository.upload(
        groupId,
        file: file,
        title: title,
        contentType: contentType,
        cancelToken: cancelToken,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      _toast('영상을 올렸어요');
    } catch (e) {
      _toast(cancelToken.isCancelled
          ? '업로드를 취소했어요'
          : errorMessageOf(e, fallback: '업로드에 실패했어요. 다시 시도해주세요'));
    }
    if (!mounted) return;
    setState(() => _progress = null);
    await _load();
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
              '용량이 크면 Wi-Fi 를 권장해요. 올리는 동안 앱을 닫지 마세요.',
              style: TextStyle(fontSize: 12, color: AppColors.gray500),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(context, title), child: const Text('올리기')),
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
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('아니요')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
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
        MaterialPageRoute(builder: (_) => VideoPlayerScreen(url: url, title: _titleOf(video))),
      );
    } catch (e) {
      _toast(errorMessageOf(e));
    }
  }

  Future<void> _onMenu(String action, GroupVideo video) async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) return;
    switch (action) {
      case 'delete':
        if (!await _confirm('이 영상을 삭제할까요? 되돌릴 수 없어요.', '삭제')) return;
        try {
          await Di.videoRepository.delete(groupId, video.id);
        } catch (e) {
          _toast(errorMessageOf(e));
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

  static String _titleOf(GroupVideo video) =>
      video.title.isEmpty ? DateFormat('M월 d일의 영상').format(video.createdAt) : video.title;

  static String _sizeText(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_uploading,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_uploading) return;
        if (await _confirm('업로드를 취소하고 나갈까요?', '나가기') && context.mounted) {
          _cancelToken?.cancel();
          setState(() => _progress = null);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) Navigator.of(context).pop();
          });
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(
            children: [
              BackHeader(
                title: '우리 영상 보관함',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
        floatingActionButton: _vault == null || _uploading
            ? null
            : FloatingActionButton.extended(
                onPressed: _pickAndUpload,
                backgroundColor: _vault!.quota.isFull ? AppColors.gray400 : AppColors.primary,
                foregroundColor: AppColors.white,
                icon: const Icon(Icons.video_call_outlined),
                label: const Text('영상 올리기'),
              ),
      ),
    );
  }

  Widget _buildBody() {
    final vault = _vault;
    if (vault == null) {
      if (_error == null) {
        return const Center(child: CircularProgressIndicator(color: AppColors.primary));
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
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          _buildQuota(vault.quota),
          if (_uploading) _buildProgress(),
          if (vault.videos.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Text(
                '아직 영상이 없어요\n함께한 순간을 남겨보세요',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.gray500, height: 1.6),
              ),
            ),
          ...vault.videos.map(_buildItem),
        ],
      ),
    );
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD2C8)),
      );

  Widget _buildQuota(VideoQuota quota) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '이번 달 ${quota.used} / ${quota.limit}개',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.gray900),
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: quota.limit == 0 ? 1 : (quota.used / quota.limit).clamp(0, 1).toDouble(),
            color: AppColors.primary,
            backgroundColor: const Color(0xFFFFF1EE),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 10),
          Text(
            [
              '모찌 Lv.${quota.mochiLevel}',
              if (quota.nextLevel != null) 'Lv.${quota.nextLevel}이 되면 월 ${quota.nextLimit}개',
              '파일당 최대 ${quota.maxSizeMb}MB',
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppColors.gray500),
          ),
        ],
      ),
    );
  }

  Widget _buildProgress() {
    final progress = _progress!.clamp(0, 1).toDouble();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(18, 10, 8, 14),
      decoration: _cardDecoration,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('올리는 중 ${(progress * 100).floor()}%')),
              TextButton(onPressed: () => _cancelToken?.cancel(), child: const Text('취소')),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: LinearProgressIndicator(value: progress, color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(GroupVideo video) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: _cardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          onTap: () => _play(video),
          contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
          leading: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1EE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.play_arrow_rounded, color: AppColors.primary, size: 32),
          ),
          title: Text(_titleOf(video), maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${video.uploaderName ?? '알 수 없음'} · '
            '${DateFormat('yyyy.MM.dd').format(video.createdAt)} · ${_sizeText(video.sizeBytes)}',
            style: const TextStyle(fontSize: 12, color: AppColors.gray500),
          ),
          trailing: PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.gray400),
            onSelected: (action) => _onMenu(action, video),
            itemBuilder: (_) => [
              if (video.deletable) const PopupMenuItem(value: 'delete', child: Text('삭제')),
              if (!video.mine) const PopupMenuItem(value: 'report', child: Text('신고')),
              if (!video.mine) const PopupMenuItem(value: 'block', child: Text('올린 사람 차단')),
            ],
          ),
        ),
      ),
    );
  }
}
