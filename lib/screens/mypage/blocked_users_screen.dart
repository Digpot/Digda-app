import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/network/error_message.dart';
import '../../features/block/models/block_models.dart';
import '../../theme/colors.dart';
import '../../widgets/app_dialog.dart';

/// 마이페이지 — 차단한 사용자 목록 + 차단 해제.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  bool _loading = true;
  String? _error;
  List<BlockedUser> _users = const [];
  final Set<String> _working = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await Di.blockRepository.listBlockedUsers();
      if (!mounted) return;
      setState(() => _users = users);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = errorMessageOf(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 차단 해제 — 실수 방지를 위해 확인 팝업을 먼저 띄우고, 확인 시에만 해제한다.
  void _confirmUnblock(BlockedUser user) {
    if (_working.contains(user.userId)) return;
    showConfirmDialog(
      context,
      title: '차단을 해제할까요?',
      message:
          "'${user.name}' 님의 차단을 해제하면\n이 사용자의 일기·댓글·일정이 다시 보이게 돼요.",
      confirmLabel: '차단 해제',
      cancelLabel: '취소',
      onConfirm: () => _unblock(user),
    );
  }

  Future<void> _unblock(BlockedUser user) async {
    if (_working.contains(user.userId)) return;
    setState(() => _working.add(user.userId));
    try {
      await Di.blockRepository.unblockUser(user.userId);
      // 차단 해제 즉시 일기·일정 목록/캘린더에 다시 보이도록 콘텐츠 캐시를 비운다.
      // (안 비우면 캐시된 '필터링된' 목록이 남아 실시간으로 복구되지 않는다.)
      Di.diaryRepository.invalidateCaches();
      Di.scheduleRepository.invalidateCaches();
      if (!mounted) return;
      setState(() {
        _users = _users.where((u) => u.userId != user.userId).toList();
      });
      if (mounted) {
        showAppSnackBar(context, "'${user.name}' 님을 차단 해제했어요");
      }
    } catch (e) {
      if (mounted) showErrorDialog(context, errorMessageOf(e));
    } finally {
      if (mounted) setState(() => _working.remove(user.userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              color: AppColors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.arrow_back_ios,
                        size: 20, color: AppColors.gray900),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    '차단 사용자 관리',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                      color: AppColors.gray900,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 14,
                  color: AppColors.gray700,
                ),
              ),
              const SizedBox(height: 16),
              TextButton(onPressed: _load, child: const Text('다시 시도')),
            ],
          ),
        ),
      );
    }
    if (_users.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block_rounded, size: 48, color: AppColors.gray300),
              SizedBox(height: 16),
              Text(
                '차단한 사용자가 없어요',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: AppColors.gray500,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        itemCount: _users.length,
        separatorBuilder: (_, __) => const SizedBox(height: 4),
        itemBuilder: (_, i) => _row(_users[i]),
      ),
    );
  }

  Widget _row(BlockedUser user) {
    final busy = _working.contains(user.userId);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.gray100,
            backgroundImage:
                (user.profileImage != null && user.profileImage!.isNotEmpty)
                    ? NetworkImage(user.profileImage!)
                    : null,
            child: (user.profileImage == null || user.profileImage!.isEmpty)
                ? const Icon(Icons.person, color: AppColors.gray400)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              user.name,
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: AppColors.gray900,
              ),
            ),
          ),
          TextButton(
            onPressed: busy ? null : () => _confirmUnblock(user),
            style: TextButton.styleFrom(
              backgroundColor: AppColors.gray100,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(
                    '차단 해제',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.gray700,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
