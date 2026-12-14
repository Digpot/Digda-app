import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format/money.dart';
import '../../features/character/models/character_models.dart';
import '../../features/character/widgets/mochi_character_view.dart';
import '../../theme/card_style.dart';
import '../../features/group_room/models/group_room_models.dart';
import '../../features/ledger/models/ledger_models.dart';
import '../../features/notification/models/notification_models.dart';
import '../../theme/colors.dart';
import '../../theme/season.dart';
import '../../widgets/group_default_avatar.dart';
import '../../widgets/header_icon_button.dart';
import '../../widgets/highlight_entry_card.dart';
import '../../widgets/notice_banner.dart';
import '../../widgets/notification_bell_icon.dart';
import '../../widgets/tap_scale.dart';
import '../../widgets/winter/winter_decor.dart';
import 'hero_headline.dart';

/// 그룹 홈의 **표현 계층**. 데이터 로딩·다이얼로그는 `GroupHomeScreen` 이 맡고,
/// 여기는 받은 값을 그리기만 한다.
///
/// 2.6.0 개편 — 토스·당근식 "연회색 바탕 + 흰 카드" 구조.
///  1. 상단 바: 그룹 이름(눌러서 전환) · 알림 · 설정
///  2. 큰 인사말 + 크리스마스 D-day · 멤버 칩
///  3. 다가오는 일정 카드(오늘 요약 3칸 포함)
///  4. 바로가기 4칸
///  5. 공지 · 하이라이트 · 이번 달 지출
///  6. 우리 그룹 기능 목록 · 최근 소식
/// 진한 그라데이션 히어로를 걷어내고, 크리스마스는 전구 줄·산타 모자·D-day 로만 남겼다.
class GroupHomeView extends StatefulWidget {
  const GroupHomeView({
    super.key,
    required this.userName,
    required this.today,
    required this.group,
    required this.ledger,
    required this.blockedUserIds,
    required this.activity,
    required this.activityTotal,
    required this.noticeMessage,
    required this.avatarColors,
    required this.onRefresh,
    required this.onSettings,
    required this.onSwitchGroup,
    required this.onMembers,
    required this.onSchedule,
    required this.onDiary,
    required this.onLedger,
    required this.onCharacter,
    required this.onTodo,
    required this.onGroupSettings,
    required this.onTransferOwner,
    required this.onWriteDiary,
    required this.onAddSchedule,
    required this.onQuiz,
    required this.onInvite,
    required this.onNotifications,
    required this.onActivityInfo,
    required this.onMoreActivity,
  });

  final String userName;
  final TodaySummary today;
  final ActiveGroupSummary group;
  final LedgerSummary? ledger;
  final Set<String> blockedUserIds;

  /// 화면에 그릴 소식(이미 잘라서 넘어온다).
  final List<AppNotification> activity;

  /// 전체 소식 수 — [activity] 보다 많으면 '더보기'가 뜬다.
  final int activityTotal;

  /// 대공지. 비어 있으면 배너를 그리지 않는다.
  final String noticeMessage;

  final List<Color> avatarColors;

  final Future<void> Function() onRefresh;
  final VoidCallback onSettings;
  final VoidCallback onSwitchGroup;
  final VoidCallback onMembers;
  final VoidCallback onSchedule;
  final VoidCallback onDiary;
  final VoidCallback onLedger;
  final VoidCallback onCharacter;
  final VoidCallback onTodo;
  final VoidCallback onGroupSettings;
  final VoidCallback onTransferOwner;
  final VoidCallback onWriteDiary;
  final VoidCallback onAddSchedule;
  final VoidCallback onQuiz;
  final VoidCallback onInvite;
  final VoidCallback onNotifications;
  final VoidCallback onActivityInfo;
  final VoidCallback onMoreActivity;

  /// 홈 바탕색 — 앱 원칙대로 흰색.
  static const Color background = AppColors.white;

  @override
  State<GroupHomeView> createState() => _GroupHomeViewState();
}

class _GroupHomeViewState extends State<GroupHomeView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    )..forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// 등장 애니메이션 — 위에서부터 순서대로 떠오른다.
  Widget _rise(int order, Widget child) {
    final start = (order * 0.08).clamp(0.0, 0.6);
    final curve = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, (start + 0.5).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (_, c) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - curve.value)),
          child: c,
        ),
      ),
      child: child,
    );
  }

  Widget _pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final topPad = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: ColoredBox(
        color: GroupHomeView.background,
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: widget.onRefresh,
              color: AppColors.primary,
              edgeOffset: topPad + 8,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding:
                    EdgeInsets.only(top: topPad + (isChristmasSeason ? 26 : 4)),
                children: [
                  _TopBar(
                    group: group,
                    onSwitch: widget.onSwitchGroup,
                    onSettings: widget.onSettings,
                  ),
                  const SizedBox(height: 14),
                  _rise(
                    0,
                    _Greeting(
                      userName: widget.userName,
                      group: group,
                      blockedUserIds: widget.blockedUserIds,
                      avatarColors: widget.avatarColors,
                      onMembers: widget.onMembers,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _rise(
                    1,
                    _pad(_XmasHero(
                      groupName: group.name,
                      today: widget.today,
                      nextEvent: group.nextEvent,
                      onSchedule: widget.onSchedule,
                      onDiary: widget.onDiary,
                      onUnread: widget.onNotifications,
                    )),
                  ),
                  const SizedBox(height: 22),
                  _rise(
                    2,
                    _pad(_Shortcuts(
                      isOwner: group.isOwner,
                      onDiary: widget.onWriteDiary,
                      onSchedule: widget.onAddSchedule,
                      onQuiz: widget.onQuiz,
                      onInvite: widget.onInvite,
                    )),
                  ),
                  const SizedBox(height: 22),
                  _rise(
                    2,
                    _pad(_UpcomingCard(
                      event: group.nextEvent,
                      today: widget.today,
                      onSchedule: widget.onSchedule,
                      onDiary: widget.onDiary,
                      onUnread: widget.onNotifications,
                    )),
                  ),
                  const SizedBox(height: 12),
                  if (widget.noticeMessage.isNotEmpty) ...[
                    _pad(NoticeBanner(message: widget.noticeMessage)),
                    const SizedBox(height: 12),
                  ],
                  const HighlightEntryCard(),
                  _rise(
                    3,
                    _pad(_LedgerCard(
                        summary: widget.ledger, onTap: widget.onLedger)),
                  ),
                  const SizedBox(height: 12),
                  _pad(_FeatureList(
                    isOwner: group.isOwner,
                    onSchedule: widget.onSchedule,
                    onLedger: widget.onLedger,
                    onDiary: widget.onDiary,
                    onCharacter: widget.onCharacter,
                    onTodo: widget.onTodo,
                    onGroupSettings: widget.onGroupSettings,
                    onTransferOwner: widget.onTransferOwner,
                  )),
                  const SizedBox(height: 12),
                  _pad(_ActivityCard(
                    items: widget.activity,
                    moreCount: widget.activityTotal - widget.activity.length,
                    onItemTap: widget.onNotifications,
                    onEmptyCta: widget.onWriteDiary,
                    onInfo: widget.onActivityInfo,
                    onMore: widget.onMoreActivity,
                  )),
                  const SizedBox(height: 110), // FAB · 하단 탭에 가리지 않게
                ],
              ),
            ),
            // 겨울 — 상태바 아래 전구 줄. 스크롤과 무관하게 화면 위에 걸려 있다.
            // 상태바 영역 — 스크롤된 카드가 전구 줄·시계 아래로 비치지 않게 바탕색으로 덮는다.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: topPad + (isChristmasSeason ? 22 : 0),
              child: const IgnorePointer(
                child: ColoredBox(color: GroupHomeView.background),
              ),
            ),
            if (isChristmasSeason)
              Positioned(
                left: 0,
                right: 0,
                top: topPad - 4,
                child: const IgnorePointer(child: StringLights(height: 24)),
              ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  공용 카드
// ────────────────────────────────────────────────────────────

/// 흰 카드. 테두리·그림자 없이 바탕과의 명도 차로만 떠 보이게 한다(토스식).
class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding,
      decoration: softCard(radius: 24),
      child: child,
    );
    return onTap == null
        ? card
        : TapScale(onTap: onTap, scale: 0.98, child: card);
  }
}

/// 카드 안 제목 줄 — "다가오는 일정 · 전체 >" 처럼 오른쪽에 보조 액션을 둔다.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.title, {this.action, this.onAction, this.trailing});

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 17,
              letterSpacing: -0.4,
              color: AppColors.gray900,
            ),
          ),
        ),
        if (trailing != null) trailing!,
        if (action != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action!,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      color: AppColors.gray500,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppColors.gray400),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ① 상단 바 — 그룹 이름(전환) · 알림 · 설정
// ────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.group,
    required this.onSwitch,
    required this.onSettings,
  });

  final ActiveGroupSummary group;
  final VoidCallback onSwitch;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final thumb = group.thumbnailImage;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TapScale(
                onTap: onSwitch,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 그룹 썸네일 + 산타 모자
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: (thumb != null && thumb.isNotEmpty)
                                ? Image.network(
                                    thumb,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        GroupDefaultAvatar(
                                      size: 32,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  )
                                : GroupDefaultAvatar(
                                    size: 32,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                          ),
                        ),
                        const Positioned(
                            left: -8, top: -12, child: SantaHat(size: 22)),
                      ],
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w700,
                          fontSize: 19,
                          letterSpacing: -0.5,
                          color: AppColors.gray900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        size: 24, color: AppColors.gray700),
                  ],
                ),
              ),
            ),
          ),
          const NotificationBellIcon(color: AppColors.gray800),
          HeaderIconButton(
            icon: Icons.settings_outlined,
            tooltip: '설정',
            onTap: onSettings,
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ② 인사말 — 큰 글씨 두 줄 + 크리스마스 D-day · 멤버 칩
// ────────────────────────────────────────────────────────────

class _Greeting extends StatelessWidget {
  const _Greeting({
    required this.userName,
    required this.group,
    required this.blockedUserIds,
    required this.avatarColors,
    required this.onMembers,
  });

  final String userName;
  final ActiveGroupSummary group;
  final Set<String> blockedUserIds;
  final List<Color> avatarColors;
  final VoidCallback onMembers;

  /// 시간대에 맞춘 인사 — 하루 종일 "안녕하세요"만 뜨면 화면이 살아 있지 않다.
  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 6) return '늦은 밤이에요 🌙';
    if (isChristmasSeason && h < 11) return '포근한 아침이에요 ❄️';
    if (isChristmasSeason && h < 17) return '따뜻한 겨울 보내요 🎄';
    if (h < 11) return '좋은 아침이에요 ☀️';
    if (h < 17) return '오늘도 반가워요 👋';
    if (h < 21) return '오늘 하루 어땠어요? 🌆';
    return '편안한 밤 되세요 🌙';
  }

  @override
  Widget build(BuildContext context) {
    final name = userName.isNotEmpty ? userName : '회원';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$name님,\n${_greeting()}',
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 25,
              height: 1.36,
              letterSpacing: -0.8,
              color: AppColors.gray900,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MembersChip(
                group: group,
                blockedUserIds: blockedUserIds,
                avatarColors: avatarColors,
                onTap: onMembers,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 겹친 아바타 + "4명 함께 >" — 누르면 멤버 목록.
class _MembersChip extends StatelessWidget {
  const _MembersChip({
    required this.group,
    required this.blockedUserIds,
    required this.avatarColors,
    required this.onTap,
  });

  final ActiveGroupSummary group;
  final Set<String> blockedUserIds;
  final List<Color> avatarColors;
  final VoidCallback onTap;

  bool _isBlocked(MembershipSummary m) =>
      m.userId != null && blockedUserIds.contains(m.userId);

  @override
  Widget build(BuildContext context) {
    final shown = group.members.take(4).toList();
    const size = 24.0;
    const step = 16.0;
    return TapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 4, 8, 4),
        decoration: BoxDecoration(
          color: AppColors.gray50,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: size,
              width: shown.isEmpty ? 0 : size + (shown.length - 1) * step,
              child: Stack(
                children: [
                  for (var i = 0; i < shown.length; i++)
                    Positioned(
                      left: i * step,
                      child: Opacity(
                        opacity: _isBlocked(shown[i]) ? 0.45 : 1,
                        child: _Avatar(
                          member: shown[i],
                          color: avatarColors[i % avatarColors.length],
                          blocked: _isBlocked(shown[i]),
                          size: size,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${group.memberCount}명 함께',
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.gray800,
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                size: 17, color: AppColors.gray400),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.member,
    required this.color,
    this.blocked = false,
    this.size = 30,
  });
  final MembershipSummary member;
  final Color color;
  final bool blocked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final img = member.profileImage;
    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.6),
      ),
      child: ClipOval(
        child: (img != null && img.isNotEmpty)
            ? Image.network(
                img,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(),
              )
            : _fallback(),
      ),
    );
    if (!blocked) return avatar;
    // 차단된 멤버 — 작은 차단 배지를 우하단에 겹쳐 표시한다.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          right: -1,
          bottom: -1,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.2),
            ),
            child: const Icon(Icons.block, size: 7, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _fallback() {
    final initial = member.name.isNotEmpty ? member.name.substring(0, 1) : '?';
    return Container(
      color: color.withValues(alpha: 0.16),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: 'Pretendard',
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
          color: color,
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ③ 다가오는 일정 + 오늘 요약
// ────────────────────────────────────────────────────────────

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({
    required this.event,
    required this.today,
    required this.onSchedule,
    required this.onDiary,
    required this.onUnread,
  });

  final HomeNextEvent? event;
  final TodaySummary today;
  final VoidCallback onSchedule;
  final VoidCallback onDiary;
  final VoidCallback onUnread;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      child: Column(
        children: [
          _CardTitle('다가오는 일정', action: '전체', onAction: onSchedule),
          const SizedBox(height: 14),
          TapScale(
            onTap: onSchedule,
            scale: 0.98,
            child: _EventRow(event: event),
          ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final HomeNextEvent? event;

  static Color _colorOf(String hex) {
    var h = hex.replaceAll('#', '').toUpperCase();
    // 시즌 중 겨울색으로 저장된 일정도 코랄로 보여 준다.
    if (h == 'D63D4E') h = 'FF6B6B';
    final v = int.tryParse('FF$h', radix: 16);
    return v == null ? AppColors.eventRed : Color(v);
  }

  @override
  Widget build(BuildContext context) {
    final e = event;
    if (e == null) {
      return Row(
        children: [
          Container(
            width: 52,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.gray50,
              borderRadius: BorderRadius.circular(16),
            ),
            child:
                const Icon(Icons.event_note_rounded, color: AppColors.gray400),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '아직 잡힌 일정이 없어요',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: AppColors.gray700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '함께할 날을 먼저 잡아 볼까요?',
                  style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 13,
                      color: AppColors.gray500),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final color = _colorOf(e.color);
    final now = DateTime.now();
    final day = DateTime(e.startDate.year, e.startDate.month, e.startDate.day);
    final diff = day.difference(DateTime(now.year, now.month, now.day)).inDays;
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return Row(
      children: [
        // 날짜 블록 — 달력 한 장처럼 "12월 / 14 / 일".
        Container(
          width: 52,
          height: 56,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.month}월',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  color: color,
                ),
              ),
              Text(
                '${day.day}',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w800,
                  fontSize: 21,
                  height: 1.1,
                  color: color,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                  letterSpacing: -0.4,
                  color: AppColors.gray900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${weekdays[day.weekday - 1]}요일 · ${_timeText(e)}',
                style: const TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 13,
                  color: AppColors.gray500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: diff <= 0 ? AppColors.primary : AppColors.gray50,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            diff <= 0 ? '오늘' : (diff == 1 ? '내일' : 'D-$diff'),
            style: TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: diff <= 0 ? AppColors.white : AppColors.gray700,
            ),
          ),
        ),
      ],
    );
  }

  /// "하루 종일" / "오후 7시 30분".
  static String _timeText(HomeNextEvent e) {
    if (e.allDay) return '하루 종일';
    final raw = e.startTime;
    if (raw == null || raw.isEmpty) return '하루 종일';
    final parts = raw.split(':');
    final h = int.tryParse(parts.first);
    if (h == null) return '하루 종일';
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final period = h < 12 ? '오전' : '오후';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return m > 0 ? '$period $h12시 $m분' : '$period $h12시';
  }
}

/// 홈 맨 위 크리스마스 카드 — 딥그린 + 눈 + 전구 + 산타 모자 쓴 모찌.
/// 겨울 시즌이 아니면 코랄 카드로, D-day 대신 오늘 요약만 보여 준다.
class _XmasHero extends StatelessWidget {
  const _XmasHero({
    required this.groupName,
    required this.today,
    this.nextEvent,
    required this.onSchedule,
    required this.onDiary,
    required this.onUnread,
  });

  final String groupName;
  final HomeNextEvent? nextEvent;
  final TodaySummary today;
  final VoidCallback onSchedule;
  final VoidCallback onDiary;
  final VoidCallback onUnread;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final colors = isChristmasSeason
        ? const [Color(0xFF2C7A5B), Color(0xFF1F5C46), Color(0xFF17473A)]
        : [Color(0xFFFF8A80), AppColors.primary, Color(0xFFF0566A)];

    // 크리스마스 → 새해 → 다음 일정 순으로 D-day 가 이어진다(hero_headline.dart).
    final h = HeroHeadline.of(
      now: now,
      groupName: groupName,
      christmasSeason: isChristmasSeason,
      nextEventTitle: nextEvent?.title,
      nextEventDate: nextEvent?.startDate,
    );
    final kicker = h.kicker;
    final headline = h.headline;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: colors[1].withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          if (isChristmasSeason) ...[
            const Positioned.fill(
                child: IgnorePointer(child: SnowFall(count: 30))),
            const Positioned(
              left: 0,
              right: 0,
              top: -4,
              child: IgnorePointer(child: StringLights(height: 24)),
            ),
            // 바닥 눈 언덕
            Positioned(
              left: -20,
              right: -20,
              bottom: -36,
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.elliptical(260, 60)),
                ),
              ),
            ),
          ],
          Padding(
            padding: EdgeInsets.fromLTRB(20, isChristmasSeason ? 30 : 20, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              kicker,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Pretendard',
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            headline,
                            style: const TextStyle(
                              fontFamily: 'Pretendard',
                              fontWeight: FontWeight.w800,
                              fontSize: 27,
                              height: 1.25,
                              letterSpacing: -0.8,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 산타 모자 쓴 모찌
                    SizedBox(
                      width: 120,
                      height: 120,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Positioned(
                            left: -20,
                            right: -20,
                            bottom: -20,
                            child: MochiCharacterView(
                              appearance: MochiAppearance.coral,
                              stage: CharacterStage.bloom,
                              size: 160,
                              expression: MochiEmotion.happy,
                              part: MochiCharacterPart.body,
                            ),
                          ),
                          // 모찌와 같은 자리·크기로 겹쳐 정수리에 정확히 씌운다.
                          if (isChristmasSeason)
                            const Positioned(
                              left: -20,
                              right: -20,
                              bottom: -20,
                              child: MochiSantaHat(size: 160),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                            child: _HeroStat(
                                label: '오늘 일정',
                                count: today.scheduleCount,
                                onTap: onSchedule)),
                        _heroDivider(),
                        Expanded(
                            child: _HeroStat(
                                label: '새 일기',
                                count: today.newDiaryCount,
                                onTap: onDiary)),
                        _heroDivider(),
                        Expanded(
                            child: _HeroStat(
                                label: '안 읽은 소식',
                                count: today.unreadCount,
                                onTap: onUnread,
                                dot: today.unreadCount > 0)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _heroDivider() => VerticalDivider(
        width: 1,
        thickness: 1,
        indent: 14,
        endIndent: 14,
        color: Colors.white.withValues(alpha: 0.18),
      );
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.count,
    required this.onTap,
    this.dot = false,
  });

  final String label;
  final int count;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                ),
                if (dot) ...[
                  const SizedBox(width: 4),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                        color: Color(0xFFFFD166), shape: BoxShape.circle),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w500,
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.82),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ④ 바로가기
// ────────────────────────────────────────────────────────────

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({
    required this.isOwner,
    required this.onDiary,
    required this.onSchedule,
    required this.onQuiz,
    required this.onInvite,
  });

  final bool isOwner;
  final VoidCallback onDiary;
  final VoidCallback onSchedule;
  final VoidCallback onQuiz;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      _Shortcut(
          icon: Icons.edit_rounded,
          label: '일기 쓰기',
          tint: const Color(0xFFF59F00),
          onTap: onDiary),
      _Shortcut(
          icon: Icons.add_rounded,
          label: '일정 추가',
          tint: AppColors.primary,
          onTap: onSchedule,
          hat: true),
      _Shortcut(
          icon: Icons.auto_awesome_rounded,
          label: '퀴즈',
          tint: const Color(0xFF845EF7),
          onTap: onQuiz),
      // 초대 코드 발급은 방장만 (서버도 NOT_GROUP_ROOM_OWNER 로 막는다).
      if (isOwner)
        _Shortcut(
            icon: Icons.person_add_alt_1_rounded,
            label: '초대',
            tint: const Color(0xFF339AF0),
            onTap: onInvite),
    ];
    return Row(children: [for (final w in items) Expanded(child: w)]);
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.tint,
    required this.onTap,
    this.hat = false,
  });

  final IconData icon;
  final String label;
  final Color tint;
  final VoidCallback onTap;

  /// + 버튼에는 시즌 산타 모자를 씌운다.
  final bool hat;

  @override
  Widget build(BuildContext context) {
    Widget badge = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon, size: 24, color: tint),
    );
    if (hat) badge = SantaHatOn(hatSize: 24, child: badge);
    return TapScale(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          badge,
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w600,
              fontSize: 13,
              letterSpacing: -0.2,
              color: AppColors.gray700,
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ⑤ 이번 달 지출
// ────────────────────────────────────────────────────────────

class _LedgerCard extends StatelessWidget {
  const _LedgerCard({required this.summary, required this.onTap});

  final LedgerSummary? summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = summary?.totalAmount ?? 0;
    final count = summary?.entryCount ?? 0;
    final month = DateTime.now().month;
    final empty = count == 0;
    return _Card(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF12B886).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.account_balance_wallet_rounded,
                size: 22, color: Color(0xFF12B886)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$month월에 우리가 쓴 돈',
                  style: const TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    color: AppColors.gray500,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    empty ? '첫 지출을 기록해 보세요' : formatWon(total),
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: empty ? 17 : 22,
                      letterSpacing: empty ? -0.3 : -0.8,
                      color: empty ? AppColors.gray600 : AppColors.gray900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!empty)
            Text(
              '$count건',
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.gray500,
              ),
            ),
          const Icon(Icons.chevron_right_rounded,
              size: 22, color: AppColors.gray400),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ⑥ 우리 그룹 기능 목록
// ────────────────────────────────────────────────────────────

class _FeatureList extends StatelessWidget {
  const _FeatureList({
    required this.isOwner,
    required this.onSchedule,
    required this.onLedger,
    required this.onDiary,
    required this.onCharacter,
    required this.onTodo,
    required this.onGroupSettings,
    required this.onTransferOwner,
  });

  final bool isOwner;
  final VoidCallback onSchedule;
  final VoidCallback onLedger;
  final VoidCallback onDiary;
  final VoidCallback onCharacter;
  final VoidCallback onTodo;
  final VoidCallback onGroupSettings;
  final VoidCallback onTransferOwner;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 6),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 8, bottom: 6),
            child: _CardTitle('우리 그룹'),
          ),
          _FeatureRow(
              icon: Icons.calendar_month_rounded,
              tint: AppColors.primary,
              title: '일정 관리',
              caption: '우리 모임 일정을 한눈에',
              onTap: onSchedule),
          _FeatureRow(
              icon: Icons.account_balance_wallet_rounded,
              tint: const Color(0xFF12B886),
              title: '우리 가계부',
              caption: '일정에 쓴 돈 정리',
              onTap: onLedger),
          _FeatureRow(
              icon: Icons.auto_stories_rounded,
              tint: const Color(0xFFF59F00),
              title: '그림일기',
              caption: '오늘의 추억 남기기',
              onTap: onDiary),
          _FeatureRow(
              icon: Icons.favorite_rounded,
              tint: const Color(0xFFF06595),
              title: '모찌 키우기',
              caption: '함께 키우는 우리 모찌',
              onTap: onCharacter),
          _FeatureRow(
              icon: Icons.check_circle_rounded,
              tint: const Color(0xFF339AF0),
              title: '투두리스트',
              caption: '같이 할 일 체크',
              onTap: onTodo),
          if (isOwner) ...[
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 6, bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: _OwnerButton(
                        icon: Icons.tune_rounded,
                        label: '그룹 설정',
                        onTap: onGroupSettings),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _OwnerButton(
                        icon: Icons.swap_horiz_rounded,
                        label: '방장 양도',
                        onTap: onTransferOwner),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 방장 전용 작은 회색 버튼 — 자주 안 쓰는 관리 메뉴라 목록 행보다 가볍게.
class _OwnerButton extends StatelessWidget {
  const _OwnerButton(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.gray50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: AppColors.gray600),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                color: AppColors.gray700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.tint,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 21, color: tint),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w600,
                      fontSize: 15.5,
                      letterSpacing: -0.3,
                      color: AppColors.gray900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 12.5,
                      color: AppColors.gray500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                size: 22, color: AppColors.gray300),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  ⑦ 최근 소식
// ────────────────────────────────────────────────────────────

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.items,
    required this.moreCount,
    required this.onItemTap,
    required this.onEmptyCta,
    required this.onInfo,
    required this.onMore,
  });

  final List<AppNotification> items;
  final int moreCount;
  final VoidCallback onItemTap;
  final VoidCallback onEmptyCta;
  final VoidCallback onInfo;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardTitle(
            '최근 소식',
            trailing: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onInfo,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.info_outline_rounded,
                    size: 18, color: AppColors.gray400),
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            _EmptyActivity(onCta: onEmptyCta)
          else ...[
            for (final n in items)
              _ActivityRow(notification: n, onTap: onItemTap),
            if (moreCount > 0)
              Center(
                child: TextButton(
                  onPressed: onMore,
                  child: Text(
                    '$moreCount개 더 보기',
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.gray600,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _EmptyActivity extends StatelessWidget {
  const _EmptyActivity({required this.onCta});

  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Column(
          children: [
            const Text('👋', style: TextStyle(fontSize: 30)),
            const SizedBox(height: 10),
            const Text(
              '아직 새 소식이 없어요',
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppColors.gray800,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '첫 기록을 남기면 여기에 쌓여요',
              style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontSize: 13,
                  color: AppColors.gray500),
            ),
            const SizedBox(height: 14),
            TapScale(
              onTap: onCta,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '첫 일기 남기기',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  (IconData, Color) get _skin {
    final type = notification.type;
    if (type.contains('diary'))
      return (Icons.auto_stories_rounded, const Color(0xFFF59F00));
    if (type.contains('schedule'))
      return (Icons.event_available_rounded, const Color(0xFF339AF0));
    if (type.contains('comment'))
      return (Icons.mode_comment_rounded, const Color(0xFF845EF7));
    if (type.contains('member') || type.contains('join')) {
      return (Icons.person_add_alt_1_rounded, const Color(0xFF12B886));
    }
    if (type.contains('quiz') ||
        type.contains('mochi') ||
        type.contains('diko')) {
      return (Icons.auto_awesome_rounded, AppColors.primary);
    }
    return (Icons.notifications_rounded, AppColors.gray500);
  }

  String get _timeAgo {
    final diff = DateTime.now().difference(notification.createdAt);
    if (diff.inMinutes < 1) return '방금';
    if (diff.inMinutes < 60) return '${diff.inMinutes}분 전';
    if (diff.inHours < 24) return '${diff.inHours}시간 전';
    if (diff.inDays < 7) return '${diff.inDays}일 전';
    final d = notification.createdAt.toLocal();
    return '${d.month}월 ${d.day}일';
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _skin;
    final unread = !notification.isRead;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title.isNotEmpty
                        ? notification.title
                        : notification.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 14.5,
                      letterSpacing: -0.2,
                      color: unread ? AppColors.gray900 : AppColors.gray700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 13,
                      color: AppColors.gray500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _timeAgo,
                  style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontSize: 11.5,
                      color: AppColors.gray400),
                ),
                if (unread) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                        color: AppColors.primary, shape: BoxShape.circle),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────
//  FAB
// ────────────────────────────────────────────────────────────

/// 홈 FAB — 단색 원 + 부드러운 그림자, 겨울엔 산타 모자.
class HomeCreateFab extends StatelessWidget {
  const HomeCreateFab({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapScale(
      onTap: onTap,
      haptic: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(Icons.add_rounded, size: 30, color: Colors.white),
          ),
          const Positioned(left: -6, top: -12, child: SantaHat()),
        ],
      ),
    );
  }
}
