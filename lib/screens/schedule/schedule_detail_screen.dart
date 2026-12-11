import 'package:digda/core/format/color_hex.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/di.dart';
import '../../core/format/money.dart';
import '../../core/network/error_message.dart';
import '../../features/block/models/block_models.dart';
import '../../features/common/models/common_models.dart';
import '../../features/report/models/report_models.dart';
import '../../features/ledger/models/ledger_models.dart';
import '../../features/membership/models/membership_models.dart';
import '../../features/schedule/models/schedule_models.dart';
import '../../theme/colors.dart';
import '../../widgets/ad_banner.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/expense_editor.dart';
import '../../widgets/ledger_style.dart';
import '../../widgets/report_block_actions.dart';
import 'schedule_copy_sheet.dart';

class ScheduleDetailScreen extends StatefulWidget {
  const ScheduleDetailScreen({super.key});

  @override
  State<ScheduleDetailScreen> createState() => _ScheduleDetailScreenState();
}

class _ScheduleDetailScreenState extends State<ScheduleDetailScreen> {
  bool _showMenu = false;
  bool _loading = true;
  bool _argsConsumed = false;
  String? _errorMessage;
  ScheduleDetail? _detail;
  String? _scheduleId;
  final TextEditingController _commentController = TextEditingController();

  /// 금액 저장 중 — 같은 금액이 두 번 들어가지 않게 막는다.
  bool _savingExpense = false;

  /// 금액 시트의 '누가 냈나요' 선택지. 처음 시트를 열 때 한 번만 받아 둔다.
  List<Membership>? _members;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsConsumed) return;
    _argsConsumed = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String) _scheduleId = args;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  /// [silent] 면 로딩 스피너로 화면을 갈아치우지 않고 조용히 다시 받아온다.
  /// 금액을 하나 추가한 뒤처럼, 화면이 이미 떠 있는 상태에서 숫자만 갱신할 때 쓴다.
  Future<void> _load({bool silent = false}) async {
    final groupId = Di.activeGroup.groupRoomId;
    final scheduleId = _scheduleId;
    if (groupId == null || scheduleId == null) {
      setState(() {
        _loading = false;
        _errorMessage = '일정 정보를 불러올 수 없어요';
      });
      return;
    }
    setState(() {
      if (!silent) _loading = true;
      _errorMessage = null;
    });
    try {
      final detail = await Di.scheduleRepository.detail(groupId, scheduleId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = errorMessageOf(e);
      });
    }
  }


  /// 일정 상세에서 금액을 바로 추가한다. 여기서 저장하면 **그 자리에서 서버에 반영**된다
  /// — 일정 수정 화면처럼 '수정 완료'를 한 번 더 누를 필요가 없다.
  ///
  /// 일정 수정(PUT)이 아니라 지출 단건 추가 API 를 쓰는 이유: PUT 의 expenses 는 전체
  /// 교체라, 이 화면이 들고 있지 않은(그 사이 다른 멤버가 넣은) 금액을 덮어 지운다.
  Future<void> _onAddExpenseTap() async {
    if (_savingExpense) return;
    final groupId = Di.activeGroup.groupRoomId;
    final scheduleId = _scheduleId;
    if (groupId == null || scheduleId == null) return;

    final members = await _loadMembersForPicker(groupId);
    if (!mounted) return;

    final written = await showExpenseEditSheet(context, members: members);
    if (written == null || !mounted) return;

    setState(() => _savingExpense = true);
    try {
      await Di.scheduleRepository.addExpense(groupId, scheduleId, written);
      if (!mounted) return;
      await _load(silent: true);
      if (!mounted) return;
      setState(() => _savingExpense = false);
      showAppSnackBar(context, '금액을 추가했어요');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingExpense = false);
      showErrorDialog(context, errorMessageOf(e));
    }
  }

  /// '누가 냈나요' 선택지에 쓸 그룹원. 상세 화면은 평소 구성원 목록이 필요 없으니
  /// 금액 시트를 열 때 한 번만 받아 들고 있는다. 실패해도 금액 입력 자체는 막지 않는다
  /// (낸 사람은 선택 항목이라 비워둔 채로 저장할 수 있다).
  Future<List<Membership>> _loadMembersForPicker(String groupId) async {
    final cached = _members;
    if (cached != null) return cached;
    try {
      final members = await Di.membershipRepository.list(groupId);
      _members = members;
      return members;
    } catch (_) {
      return const [];
    }
  }
  Future<void> _onEditTap() async {
    setState(() => _showMenu = false);
    await Navigator.of(context)
        .pushNamed('/add-schedule', arguments: _scheduleId);
    if (!mounted) return;
    _load();
  }

  /// 여러 날짜에 복사하기 — 멀티 날짜 선택 시트를 띄우고, 성공 시 완료 팝업.
  Future<void> _onCopyTap() async {
    setState(() => _showMenu = false);
    final schedule = _detail?.schedule;
    if (schedule == null) return;
    final copiedCount = await showScheduleCopySheet(context, schedule: schedule);
    if (!mounted || copiedCount == null) return;
    await showInfoDialog(
      context,
      '일정 복사 완료',
      '선택한 $copiedCount개 날짜에\n\'${schedule.title}\' 일정을 복사했어요.',
    );
  }

  Future<void> _submitComment() async {
    final groupId = Di.activeGroup.groupRoomId;
    final scheduleId = _scheduleId;
    final text = _commentController.text.trim();
    if (groupId == null || scheduleId == null || text.isEmpty) return;
    // 전송 중 더블탭으로 같은 댓글이 두 번 등록되지 않도록, await 전에 비운다.
    // (두 번째 탭은 빈 텍스트로 즉시 반환) 실패 시 입력값을 복원한다.
    _commentController.clear();
    try {
      await Di.commentRepository.writeOnSchedule(
        groupRoomId: groupId,
        scheduleId: scheduleId,
        text: text,
      );
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      _commentController.text = text;
      showErrorDialog(context, errorMessageOf(e));
    }
  }

  void _onDeleteTap() {
    setState(() => _showMenu = false);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          '일정 삭제',
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: AppColors.gray900,
          ),
        ),
        content: const Text(
          '이 일정을 삭제하시겠습니까?',
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w400,
            fontSize: 14,
            color: AppColors.gray700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              '취소',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w500,
                fontSize: 14,
                color: AppColors.gray500,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final groupId = Di.activeGroup.groupRoomId;
              final scheduleId = _scheduleId;
              if (groupId == null || scheduleId == null) {
                Navigator.of(context).pop();
                return;
              }
              try {
                await Di.scheduleRepository.delete(groupId, scheduleId);
                if (!mounted) return;
                Navigator.of(context).pop();
              } catch (e) {
                if (!mounted) return;
                showErrorDialog(context, errorMessageOf(e));
              }
            },
            child: const Text(
              '삭제',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool get _isMine {
    final by = _detail?.schedule.createdBy.id;
    final myId = Di.userSession.profile?.id;
    return by != null && myId != null && by == myId;
  }

  /// 신고/숨김/차단 후 — 목록 캐시를 비우고 일정 화면을 닫는다(일정은 목록에서 제외됨).
  void _afterHidden() {
    Di.scheduleRepository.invalidateCaches();
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _onReportSchedule() async {
    setState(() => _showMenu = false);
    final s = _detail?.schedule;
    if (s == null) return;
    final ok = await showReportSheet(
      context,
      targetType: ReportTargetType.schedule,
      targetId: s.id,
      groupRoomId: Di.activeGroup.groupRoomId,
    );
    if (ok) _afterHidden();
  }

  Future<void> _onBlockScheduleAuthor() async {
    setState(() => _showMenu = false);
    final s = _detail?.schedule;
    if (s == null) return;
    final ok = await confirmBlockUser(
      context,
      userId: s.createdBy.id,
      userName: s.createdBy.name,
    );
    if (ok) _afterHidden();
  }

  /// 일정 댓글 더보기 — 신고/숨기기/작성자 차단. 성공 시 상세 재로드.
  Future<void> _onCommentAction(CommentEntity comment) async {
    final myId = Di.userSession.profile?.id;
    if (myId != null && comment.createdBy.id == myId) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ScheduleCommentActionSheet(
        authorName: comment.createdBy.name,
      ),
    );
    if (!mounted || action == null) return;
    bool ok = false;
    switch (action) {
      case 'report':
        ok = await showReportSheet(
          context,
          targetType: ReportTargetType.comment,
          targetId: comment.id,
          groupRoomId: Di.activeGroup.groupRoomId,
        );
        break;
      case 'block':
        ok = await confirmBlockUser(
          context,
          userId: comment.createdBy.id,
          userName: comment.createdBy.name,
        );
        break;
    }
    if (ok && mounted) _load();
  }

  Color _parseHex(String hex) {
    final cleaned = legacyHex(hex);
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : AppColors.eventRed;
  }

  /// '14:00' → '오후 2시', '14:30' → '오후 2시 30분'.
  String _formatKoreanTime(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return hhmm;
    final period = h < 12 ? '오전' : '오후';
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    if (m == 0) return '$period $hour12시';
    return '$period $hour12시 ${m.toString().padLeft(2, '0')}분';
  }

  String _formatDate(DateTime d) {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return '${d.year}년 ${d.month}월 ${d.day}일 (${weekdays[d.weekday - 1]})';
  }

  /// 댓글 작성 시각 — 당일 여부와 무관하게 항상 날짜를 붙인 통일 형식(예: 2026.11.02 14:32).
  /// 작성일시가 없는 오래된 댓글은 빈 문자열(날짜를 임의로 만들지 않는다).
  String _formatCommentTime(DateTime? t) {
    if (t == null) return '';
    return DateFormat('yyyy.MM.dd HH:mm').format(t.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    // 차단/신고로 숨겨진 일정은 댓글 입력·광고를 감춰 안내 화면만 남긴다.
    final isHidden = _detail?.schedule.hidden ?? false;
    return Scaffold(
      backgroundColor: AppColors.white,
      resizeToAvoidBottomInset: true,
      // 하단은 SafeArea 로 인셋을 소비하지 않고, 댓글 입력바가 직접
      // MediaQuery.padding.bottom 을 더해 화면 바닥에 밀착시킨다.
      // (소비해 버리면 입력바가 시스템 인셋만큼 위로 떠 아래에 빈 공간이 생김 —
      //  일기 상세 화면과 동일한 도킹 방식으로 통일)
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildBody()),
                if (!isHidden) ...[
                  // 배너 광고 — 스크롤 밖, 댓글바 바로 위 고정.
                  // (스크롤 안에 두면 내용이 짧을 때 화면 중간에 떠 버린다)
                  const AdBanner(padding: EdgeInsets.only(top: 8)),
                  _buildBottomCommentBar(),
                ],
              ],
            ),
            if (_showMenu) ...[
              GestureDetector(
                onTap: () => setState(() => _showMenu = false),
                child: Container(color: Colors.transparent),
              ),
              Positioned(
                top: 44,
                right: 24,
                child: _buildDropdownMenu(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: const Icon(
              Icons.arrow_back_ios,
              size: 14,
              color: AppColors.gray900,
            ),
          ),
          const SizedBox(width: 16),
          const Text(
            '일정 상세',
            style: TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 20,
              color: AppColors.gray900,
            ),
          ),
          const Spacer(),
          if (_detail != null && !(_detail!.schedule.hidden))
            GestureDetector(
              onTap: () => setState(() => _showMenu = !_showMenu),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.more_horiz,
                  size: 22,
                  color: AppColors.gray700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppColors.gray400),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                  color: AppColors.gray700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _load,
              child: const Text(
                '다시 시도',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final detail = _detail!;
    final schedule = detail.schedule;
    // 차단/신고로 숨겨진 일정 — 본문(제목·시간·참여자) 대신 안내만 보여준다.
    // (목록에선 서버가 제외하지만, 알림 딥링크·캐시 등으로 직접 들어온 경우 방어)
    if (schedule.hidden) return _buildHiddenSchedule(schedule);
    final accent = _parseHex(schedule.color);
    String timeLabel;
    if (schedule.allDay) {
      timeLabel = '종일';
    } else if (schedule.startTime != null && schedule.endTime != null) {
      timeLabel =
          '${_formatKoreanTime(schedule.startTime!)} - ${_formatKoreanTime(schedule.endTime!)}';
    } else if (schedule.startTime != null) {
      timeLabel = _formatKoreanTime(schedule.startTime!);
    } else {
      timeLabel = '시간 미지정';
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.event, size: 36, color: accent),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              schedule.title,
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w700,
                fontSize: 22,
                color: accent,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _formatDate(schedule.startDate) +
                (schedule.endDate.isAtSameMomentAs(schedule.startDate)
                    ? ''
                    : ' ~ ${_formatDate(schedule.endDate)}'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: AppColors.gray900,
            ),
          ),
          const SizedBox(height: 24),
          // 시간·참가자는 한 카드로 묶는다. 예전에는 아이콘 줄 두 개가 배경 없이
          // 떠 있어 아래 지출 카드와 위계가 안 잡혔다.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.gray50,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  _buildInfoRow(
                    icon: Icons.schedule,
                    text: timeLabel,
                  ),
                  const SizedBox(height: 14),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: schedule.participants.isEmpty
                        ? null
                        : () => _showParticipantPopup(schedule.participants),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline,
                          size: 20,
                          color: AppColors.gray400,
                        ),
                        const SizedBox(width: 14),
                        if (schedule.participants.isEmpty)
                          const Text(
                            '참가자 없음',
                            style: TextStyle(
                              fontFamily: 'Pretendard',
                              fontWeight: FontWeight.w400,
                              fontSize: 15,
                              color: AppColors.gray500,
                            ),
                          )
                        else
                          Expanded(child: _buildParticipantAvatars(schedule)),
                        if (schedule.participants.isNotEmpty)
                          const Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: AppColors.gray400,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildExpenseSection(schedule),
          const SizedBox(height: 24),
          _buildComments(detail),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// 이 일정에 쓴 돈. 지출이 없으면 '금액 추가' 유도 카드를 대신 보여준다
  /// (빈 섹션을 통째로 숨기면 가계부 기능이 있다는 걸 알 방법이 없다).
  ///
  /// 카드 어디를 눌러도 금액 추가 시트가 열리고, 거기서 저장하면 **바로 서버에 반영**된다.
  /// 예전엔 금액 하나 적으려고 일정 수정 화면까지 들어갔다 나와야 했다.
  Widget _buildExpenseSection(Schedule schedule) {
    final expenses = schedule.expenses;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onAddExpenseTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          decoration: BoxDecoration(
            color: AppColors.ledgerSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gray100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined,
                      size: 18, color: AppColors.gray600),
                  const SizedBox(width: 8),
                  const Text(
                    '이 일정에 쓴 돈',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.gray700,
                    ),
                  ),
                  const Spacer(),
                  // 저장 중엔 금액 자리에 스피너를 둔다 — 총액이 곧 바뀔 자리라
                  // 다른 데 띄우면 무엇을 기다리는지 알 수 없다.
                  if (_savingExpense)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Text(
                      formatWon(schedule.expenseTotal),
                      style: const TextStyle(
                        fontFamily: 'Pretendard',
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: AppColors.ledgerInk,
                      ),
                    ),
                ],
              ),
              if (expenses.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 10, bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '아직 기록된 금액이 없어요',
                          style: TextStyle(
                            fontFamily: 'Pretendard',
                            fontWeight: FontWeight.w400,
                            fontSize: 13,
                            color: AppColors.gray500,
                          ),
                        ),
                      ),
                      _AddExpenseHint(),
                    ],
                  ),
                )
              else ...[
                const SizedBox(height: 12),
                for (final e in expenses) _buildExpenseRow(e),
                // 목록이 있을 때도 추가 입구를 남긴다 — 칸을 눌러도 열리지만,
                // 눌러도 되는 자리라는 걸 보여주는 표시가 하나는 있어야 한다.
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [_AddExpenseHint()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpenseRow(ScheduleExpense expense) {
    final memo = expense.memo?.trim();
    final payerName = expense.payer?.name;
    final subtitle = [
      expense.categoryLabel,
      // payer 가 없는 건 '미지정' 이거나 낸 사람이 탈퇴한 경우. 둘 다 사람 이름을
      // 지어내지 않고 분류만 보여준다.
      if (payerName != null) '$payerName 결제',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CategoryBadge(category: expense.category, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (memo != null && memo.isNotEmpty)
                      ? memo
                      : expense.categoryLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.gray900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w400,
                    fontSize: 12,
                    color: AppColors.gray500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatWon(expense.amount),
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: AppColors.ledgerInk,
            ),
          ),
        ],
      ),
    );
  }

  /// 차단/신고로 숨겨진 일정 — 일기 상세와 같은 톤의 안내 화면.
  Widget _buildHiddenSchedule(Schedule schedule) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.visibility_off_outlined,
                size: 48, color: AppColors.gray400),
            const SizedBox(height: 16),
            Text(
              hiddenReasonMessage(schedule.hiddenReason, noun: '일정'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: AppColors.gray700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow({required IconData icon, required String text}) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.gray400),
        const SizedBox(width: 14),
        Text(
          text,
          style: const TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w400,
            fontSize: 15,
            color: AppColors.gray800,
          ),
        ),
      ],
    );
  }

  Widget _buildParticipantAvatars(Schedule schedule) {
    final participants = schedule.participants.take(4).toList();
    final more = schedule.participants.length - participants.length;
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          ...List.generate(participants.length, (i) {
            final p = participants[i];
            final color = _avatarColor(i);
            return Container(
              margin: EdgeInsets.only(left: i == 0 ? 0 : -8),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: p.profileImage != null && p.profileImage!.isNotEmpty
                  ? Image.network(p.profileImage!, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _initialAvatar(p.name, color))
                  : _initialAvatar(p.name, color),
            );
          }),
          if (more > 0) ...[
            const SizedBox(width: 6),
            Text(
              '+$more',
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w500,
                fontSize: 12,
                color: AppColors.gray500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _avatarColor(int i) {
    const palette = [
      AppColors.primary,
      AppColors.blue,
      AppColors.green,
      AppColors.purple,
    ];
    return palette[i % palette.length];
  }

  Widget _initialAvatar(String name, Color color) {
    return Center(
      child: Text(
        name.isNotEmpty ? name[0] : '?',
        style: TextStyle(
          fontFamily: 'Pretendard',
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: color,
        ),
      ),
    );
  }

  void _showParticipantPopup(List<UserSummary> participants) {
    final me = Di.userSession.profile?.id;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          top: 12,
          left: 24,
          right: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.gray200,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '참여자 (${participants.length}명)',
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: AppColors.gray900,
              ),
            ),
            const SizedBox(height: 16),
            ...List.generate(participants.length, (i) {
              final p = participants[i];
              return _buildParticipantRow(p, _avatarColor(i), p.id == me);
            }),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildParticipantRow(UserSummary user, Color color, bool isMe) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            child: user.profileImage != null && user.profileImage!.isNotEmpty
                ? Image.network(user.profileImage!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _initialAvatar(user.name, color))
                : _initialAvatar(user.name, color),
          ),
          const SizedBox(width: 14),
          Text(
            user.name,
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w400,
              fontSize: 16,
              color: AppColors.gray900,
            ),
          ),
          if (isMe) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '나',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w500,
                  fontSize: 11,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildComments(ScheduleDetail detail) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '댓글 ${detail.comments.length}개',
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: AppColors.gray900,
            ),
          ),
          const SizedBox(height: 16),
          if (detail.comments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  '아직 댓글이 없어요',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                    color: AppColors.gray400,
                  ),
                ),
              ),
            )
          else
            ...List.generate(detail.comments.length, (i) {
              final c = detail.comments[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _buildCommentItem(c, _avatarColor(i)),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildCommentItem(CommentEntity c, Color avatarColor) {
    if (c.hidden) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.gray50,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.visibility_off_outlined,
                size: 16, color: AppColors.gray500),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hiddenReasonMessage(c.hiddenReason, noun: '댓글'),
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                  color: AppColors.gray500,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final myId = Di.userSession.profile?.id;
    final canModerate = myId == null || c.createdBy.id != myId;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: avatarColor.withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          clipBehavior: Clip.antiAlias,
          child: c.createdBy.profileImage != null &&
                  c.createdBy.profileImage!.isNotEmpty
              ? Image.network(c.createdBy.profileImage!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      _initialAvatar(c.createdBy.name, avatarColor))
              : _initialAvatar(c.createdBy.name, avatarColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    c.createdBy.name,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.gray900,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatCommentTime(c.createdAt),
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w400,
                      fontSize: 11,
                      color: AppColors.gray400,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                c.text,
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w400,
                  fontSize: 14,
                  color: AppColors.gray800,
                ),
              ),
            ],
          ),
        ),
        if (canModerate)
          IconButton(
            onPressed: () => _onCommentAction(c),
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.more_horiz,
                size: 18, color: AppColors.gray400),
          ),
      ],
    );
  }

  // 일기 상세(_MoreMenuOverlay) 와 동일한 팝오버 스타일.
  // 카드 폭/그림자/아이콘 박스/삭제 강조 톤을 맞춰 두 화면이 같은 더보기 메뉴를 갖도록 통일.
  Widget _buildDropdownMenu() {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 200,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MoreMenuRow(
              icon: Icons.copy_outlined,
              label: '날짜 복사',
              onTap: _onCopyTap,
            ),
            const Divider(
              height: 8,
              thickness: 1,
              color: Color(0xFFF2F4F6),
              indent: 8,
              endIndent: 8,
            ),
            _MoreMenuRow(
              icon: Icons.edit_outlined,
              label: '수정하기',
              onTap: _onEditTap,
            ),
            const Divider(
              height: 8,
              thickness: 1,
              color: Color(0xFFF2F4F6),
              indent: 8,
              endIndent: 8,
            ),
            _MoreMenuRow(
              icon: Icons.delete_outline_rounded,
              label: '삭제하기',
              iconColor: AppColors.primary,
              labelColor: AppColors.primary,
              iconBg: const Color(0xFFFFEDED),
              onTap: _onDeleteTap,
            ),
            if (!_isMine) ...[
              const Divider(
                height: 8,
                thickness: 1,
                color: Color(0xFFF2F4F6),
                indent: 8,
                endIndent: 8,
              ),
              _MoreMenuRow(
                icon: Icons.flag_outlined,
                label: '신고하기',
                onTap: _onReportSchedule,
              ),
              _MoreMenuRow(
                icon: Icons.block_outlined,
                label: '작성자 차단하기',
                iconColor: AppColors.primary,
                labelColor: AppColors.primary,
                iconBg: const Color(0xFFFFEDED),
                onTap: _onBlockScheduleAuthor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomCommentBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        16, 10, 16, MediaQuery.of(context).padding.bottom + 10,
      ),
      child: Row(
        // 입력창이 줄바꿈으로 늘어나도 전송 버튼은 하단에 붙는다.
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.gray50,
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                controller: _commentController,
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.gray900,
                ),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  hintText: '댓글을 입력하세요',
                  hintStyle: TextStyle(
                    fontFamily: 'Pretendard',
                    fontSize: 14,
                    height: 1.45,
                    color: AppColors.gray400,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _submitComment,
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_upward_rounded,
                size: 20,
                color: AppColors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 일기 상세(diary_detail_screen.dart) 의 _MoreMenuRow 와 같은 모양.
// 두 화면 모두에서 동일한 더보기 메뉴 시각 톤을 유지하기 위해 동일하게 정의.
class _MoreMenuRow extends StatelessWidget {
  const _MoreMenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = const Color(0xFF4E5968),
    this.labelColor = const Color(0xFF191F28),
    this.iconBg = const Color(0xFFF6F7F9),
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;
  final Color labelColor;
  final Color iconBg;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: labelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 일정 댓글 더보기 액션 시트 — 신고/숨기기/작성자 차단. 선택 시 코드 문자열로 pop.
class _ScheduleCommentActionSheet extends StatelessWidget {
  const _ScheduleCommentActionSheet({required this.authorName});
  final String authorName;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    Widget row(IconData icon, String label, String value, {Color? color}) {
      return InkWell(
        onTap: () => Navigator.of(context).pop(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color ?? AppColors.gray700),
              const SizedBox(width: 14),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: color ?? AppColors.gray900,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(top: 12, bottom: 8 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.gray200,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 8),
          row(Icons.flag_outlined, '신고하기', 'report'),
          row(Icons.block_outlined, "'$authorName' 님 차단하기", 'block',
              color: AppColors.primary),
        ],
      ),
    );
  }
}

/// '금액 추가' 라벨 — 카드 전체가 탭 대상이라 이건 표시일 뿐, 자체 탭 처리는 없다.
class _AddExpenseHint extends StatelessWidget {
  const _AddExpenseHint();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '금액 추가',
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: AppColors.primary,
          ),
        ),
        Icon(Icons.chevron_right, size: 16, color: AppColors.primary),
      ],
    );
  }
}
