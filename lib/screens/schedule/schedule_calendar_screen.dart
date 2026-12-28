import 'package:digda/core/format/color_hex.dart';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/di.dart';
import '../../core/format/money.dart';
import '../../core/holiday/korean_holidays.dart';
import '../../core/network/error_message.dart';
import '../../features/block/models/block_models.dart';
import '../../features/common/models/common_models.dart';
import '../../features/membership/models/membership_models.dart';
import '../../features/schedule/models/schedule_models.dart' as api;
import '../../theme/card_style.dart';
import '../../theme/colors.dart';
import '../../widgets/winter/winter_decor.dart';
import '../../widgets/ad_banner.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/month_picker_sheet.dart';
import '../../widgets/header_icon_button.dart';
import '../../widgets/notification_bell_icon.dart';

/// 일정 캘린더 뷰 모드 — 월/주.
enum _CalView { month, week }

class _Schedule {
  final String? id;
  final String title;
  final Color color;
  final DateTime start;
  final DateTime end;
  final String? time;
  final List<UserSummary> participants;
  final DateTime createdAt;
  final bool allDay;

  /// 공휴일 의사(pseudo) 일정 여부 — true 면 탭/상세 진입 없음, 레인엔 일반 일정과 동일 참여.
  final bool isHoliday;

  /// 차단/신고로 내게 숨겨진 일정. true 면 제목·참여자는 마스킹되고 '차단된 사용자'로 표시한다.
  final bool isHidden;
  final String? hiddenReason;

  /// 타임라인 정렬 키 — 종일/다일은 -1(상단), 시간 일정은 0~1439(분).
  final int sortMinutes;

  /// 타임라인 좌측 시간 레일 라벨 — '종일' 또는 '오전 7시'.
  final String railLabel;

  /// 그룹 가계부 — 이 일정에 달린 지출 합계(원). 가계부 모드 셀과 카드 금액 배지에 쓴다.
  final int expenseTotal;

  const _Schedule({
    this.id,
    required this.title,
    required this.color,
    required this.start,
    DateTime? end,
    this.time,
    this.participants = const [],
    required this.createdAt,
    this.allDay = true,
    this.isHoliday = false,
    this.isHidden = false,
    this.hiddenReason,
    this.sortMinutes = -1,
    this.railLabel = '종일',
    this.expenseTotal = 0,
  }) : end = end ?? start;

  bool get hasExpense => expenseTotal > 0;

  /// 'HH:mm[:ss]' → '오전 9시', '오후 2시 30분' 같은 한글 표기.
  static String _toKorean(String hhmm) {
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

  /// 서버 Schedule → 화면용 _Schedule.
  factory _Schedule.fromApi(api.Schedule s) {
    // 차단/신고로 숨겨진 일정 — 일기 캘린더처럼 슬롯은 남기되 내용은 가린다.
    // 제목은 '차단된 사용자', 색은 회색, 참여자/시간은 비운다.
    if (s.hidden) {
      return _Schedule(
        id: s.id,
        title: '차단된 사용자',
        color: AppColors.gray400,
        start:
            DateTime.utc(s.startDate.year, s.startDate.month, s.startDate.day),
        end: DateTime.utc(s.endDate.year, s.endDate.month, s.endDate.day),
        participants: const [],
        createdAt: s.createdAt,
        allDay: s.allDay,
        isHidden: true,
        hiddenReason: s.hiddenReason,
      );
    }
    final cleaned = legacyHex(s.color);
    final argb = int.tryParse('FF$cleaned', radix: 16);
    final color = argb != null ? Color(argb) : AppColors.eventRed;
    String? time;
    var sortMinutes = -1;
    var railLabel = '종일';
    if (s.allDay) {
      time = '종일';
    } else if (s.startTime != null) {
      time = s.endTime != null
          ? '${_toKorean(s.startTime!)} - ${_toKorean(s.endTime!)}'
          : _toKorean(s.startTime!);
      railLabel = _toKorean(s.startTime!);
      final parts = s.startTime!.split(':');
      final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
      final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      sortMinutes = h * 60 + m;
    }
    return _Schedule(
      id: s.id,
      title: s.title,
      color: color,
      start: DateTime.utc(s.startDate.year, s.startDate.month, s.startDate.day),
      end: DateTime.utc(s.endDate.year, s.endDate.month, s.endDate.day),
      time: time,
      participants: s.participants,
      createdAt: s.createdAt,
      allDay: s.allDay,
      sortMinutes: sortMinutes,
      railLabel: railLabel,
      expenseTotal: s.expenseTotal,
    );
  }

  bool get isMultiDay =>
      start.year != end.year ||
      start.month != end.month ||
      start.day != end.day;

  bool coversDay(DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  bool isStartDay(DateTime day) => isSameDay(start, day);
  bool isEndDay(DateTime day) => isSameDay(end, day);
}

class ScheduleCalendarScreen extends StatefulWidget {
  const ScheduleCalendarScreen({super.key});

  @override
  State<ScheduleCalendarScreen> createState() => _ScheduleCalendarScreenState();
}

class _ScheduleCalendarScreenState extends State<ScheduleCalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  /// 뷰 모드(월/주/일).
  _CalView _view = _CalView.month;

  /// 가계부 모드 — 켜면 달력 칸이 일정 막대 대신 그날 쓴 금액을 보여준다.
  /// (일정과 금액을 같이 띄우면 한 칸에 다섯 줄이 들어가 둘 다 안 읽힌다)
  bool _ledgerMode = false;

  /// 멤버 필터 — 그룹 구성원 목록과 선택된 userId 집합(빈 집합 = 전체).
  List<Membership> _members = [];
  final Set<String> _memberFilter = {};

  /// 멤버별 아바타 색 — userId → color.
  final Map<String, Color> _memberColors = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMembers();
      _loadSchedules();
    });
  }

  Future<void> _loadMembers() async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) return;
    try {
      final members = await Di.membershipRepository.list(groupId);
      if (!mounted) return;
      setState(() {
        _members = members;
        _memberColors.clear();
        for (final m in members) {
          final cleaned = legacyHex(m.color);
          final argb = int.tryParse('FF$cleaned', radix: 16);
          _memberColors[m.userId] =
              argb != null ? Color(argb) : AppColors.eventRed;
        }
      });
    } catch (_) {
      // 멤버 로드 실패는 필터 비활성 상태로 무시.
    }
  }

  /// 서버에서 받아온 전체 일정(필터 전).
  List<_Schedule> _allSchedules = [];

  Future<void> _loadSchedules() async {
    final groupId = Di.activeGroup.groupRoomId;
    if (groupId == null) {
      setState(() {
        _allSchedules = [];
        _applyMemberFilter();
      });
      return;
    }
    final start = DateTime.utc(_focusedDay.year, _focusedDay.month, 1);
    final end = DateTime.utc(_focusedDay.year, _focusedDay.month + 1, 0);
    try {
      final list = await Di.scheduleRepository.list(
        groupId,
        startDate: start,
        endDate: end,
      );
      if (!mounted) return;
      setState(() {
        // 차단/신고로 숨겨진 일정(hidden)은 일정 캘린더에서 '완전히 제외'한다.
        // (일기 캘린더는 하루 1편 슬롯 유지를 위해 마스킹하지만, 일정은 슬롯을
        //  남길 이유가 없어 아예 보이지 않게 한다 — B 가 A 를 차단하면 A 의 일정은 안 보임.)
        // 최신 생성 일정이 위에 표시되도록 createdAt 내림차순 정렬
        _allSchedules = list
            .where((s) => !s.hidden)
            .map(_Schedule.fromApi)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _applyMemberFilter();
      });
    } catch (e) {
      if (!mounted) return;
      showErrorDialog(context, errorMessageOf(e));
    }
  }

  /// 멤버 필터를 적용해 표시용 `_schedules` 를 갱신하고 레인을 재계산.
  /// 필터가 비어 있으면 전체 노출. 선택 시 참석자에 한 명이라도 포함되면 노출.
  void _applyMemberFilter() {
    if (_memberFilter.isEmpty) {
      _schedules = List.of(_allSchedules);
    } else {
      _schedules = _allSchedules.where((s) {
        return s.participants.any((p) => _memberFilter.contains(p.id));
      }).toList();
    }
    _rebuildHolidaySchedules();
    _computeLaneAssignments();
  }

  void _toggleMemberFilter(String userId) {
    setState(() {
      if (_memberFilter.contains(userId)) {
        _memberFilter.remove(userId);
      } else {
        _memberFilter.add(userId);
      }
      _applyMemberFilter();
    });
  }

  void _clearMemberFilter() {
    setState(() {
      _memberFilter.clear();
      _applyMemberFilter();
    });
  }

  void _changeMonth(DateTime newMonth) {
    setState(() {
      _focusedDay = newMonth;
      _selectedDay = null;
    });
    _loadSchedules();
  }

  /// '오늘' 칩 — 다른 달 탐색 후 현재 달로 즉시 복귀.
  void _goToday() {
    final now = DateTime.now();
    final sameMonth =
        _focusedDay.year == now.year && _focusedDay.month == now.month;
    setState(() {
      _focusedDay = now;
      _selectedDay = null;
    });
    if (!sameMonth) _loadSchedules();
  }

  /// 공휴일 이름. [KoreanHolidays] 가 연도별로 계산해 캐시하므로 미리 불러둘 게 없다.
  String? _getHolidayName(DateTime day) => KoreanHolidays.nameOf(day);

  // 일정 데이터 — API 로드 결과로 채워짐
  List<_Schedule> _schedules = [];

  /// 공휴일을 일반 일정과 동일하게 레인 배치하기 위한 의사(pseudo) 일정 목록.
  List<_Schedule> _holidaySchedules = [];

  /// 레인/날짜 렌더에 사용하는 전체 목록 — 사용자 일정 + 공휴일.
  List<_Schedule> get _displaySchedules =>
      [..._schedules, ..._holidaySchedules];

  /// 현재 보이는 월 그리드(6주) 범위의 공휴일을 의사 일정으로 변환.
  void _rebuildHolidaySchedules() {
    final first = DateTime.utc(_focusedDay.year, _focusedDay.month, 1);
    final gridStart = _weekSunday(first);
    final gridEnd = gridStart.add(const Duration(days: 41));
    final list = <_Schedule>[];
    // 그리드가 연말·연초에 걸치면 두 해의 공휴일이 함께 필요하다.
    KoreanHolidays.inRange(gridStart, gridEnd).forEach((date, name) {
      list.add(_Schedule(
        title: name,
        color: AppColors.eventHoliday,
        start: date,
        createdAt: DateTime.utc(2000), // 정렬 안정용 고정값
        allDay: true,
        isHoliday: true,
      ));
    });
    _holidaySchedules = list;
  }

  // 주(row)별 레인 배정: 주 일요일 → (일정 객체 → 레인 인덱스)
  final Map<DateTime, Map<_Schedule, int>> _weekLaneMap = {};
  final Map<DateTime, int> _weekMaxLane = {};

  /// 단일 일정 컴팩션 배치 시 행 정렬 기준(공휴일 위 → 긴 일정 → 시작 빠른 순 → 생성 순).
  int _rowCompare(_Schedule a, _Schedule b) {
    if (a.isHoliday != b.isHoliday) return a.isHoliday ? -1 : 1;
    final ad = a.end.difference(a.start).inDays;
    final bd = b.end.difference(b.start).inDays;
    if (ad != bd) return bd.compareTo(ad);
    final sc = a.start.compareTo(b.start);
    if (sc != 0) return sc;
    return a.createdAt.compareTo(b.createdAt);
  }

  /// 해당 날의 주(row) 시작 일요일 반환
  DateTime _weekSunday(DateTime day) {
    final d = DateTime.utc(day.year, day.month, day.day);
    return d.subtract(Duration(days: d.weekday % 7));
  }

  /// 일정 목록 기준으로 주별 레인을 탐욕 알고리즘으로 배정.
  /// 다중 날짜 일정(긴 것)이 우선적으로 낮은 레인을 차지해 가로로 이어지게 한다.
  void _computeLaneAssignments() {
    _weekLaneMap.clear();
    _weekMaxLane.clear();

    // 공휴일도 일반 일정과 같은 레인 시스템에 포함시켜, 멀티데이 일정이 공휴일과
    // 겹쳐도 한 줄로 쭉 이어지고(테트리스), 한 일정은 한 주 내내 같은 레인을 유지한다.
    final all = _displaySchedules;
    // 모든 일정이 걸치는 주 일요일 수집
    final Set<DateTime> weekSundays = {};
    for (final s in all) {
      var d = _weekSunday(s.start);
      final eDate = DateTime.utc(s.end.year, s.end.month, s.end.day);
      while (!d.isAfter(eDate)) {
        weekSundays.add(d);
        d = d.add(const Duration(days: 7));
      }
    }

    for (final weekSun in weekSundays) {
      final weekSat = weekSun.add(const Duration(days: 6));

      // 이 주에 걸치는 일정을 기간 내림차순 → 시작일 오름차순으로 정렬
      final weekSchedules = all.where((s) {
        final sd = DateTime.utc(s.start.year, s.start.month, s.start.day);
        final ed = DateTime.utc(s.end.year, s.end.month, s.end.day);
        return !ed.isBefore(weekSun) && !sd.isAfter(weekSat);
      }).toList()
        ..sort((a, b) {
          // 긴(멀티데이) 일정이 가장 낮은 레인을 우선 차지하도록 기간 내림차순 우선.
          // 이렇게 해야 공휴일·단일 일정이 낀 날에도 멀티데이 바가 한 주 내내 같은
          // 레인을 유지해 한 줄로 쭉 이어진다(테트리스). 같은 길이일 때만 공휴일을 위로.
          final aDays = a.end.difference(a.start).inDays;
          final bDays = b.end.difference(b.start).inDays;
          if (aDays != bDays) return bDays.compareTo(aDays);
          if (a.isHoliday != b.isHoliday) return a.isHoliday ? -1 : 1;
          final sc = a.start.compareTo(b.start);
          if (sc != 0) return sc;
          return a.createdAt.compareTo(b.createdAt);
        });

      // 탐욕적 레인 배정
      final List<List<_Schedule>> lanes = [];
      final Map<_Schedule, int> assignments = {};

      for (final schedule in weekSchedules) {
        final sd = DateTime.utc(
            schedule.start.year, schedule.start.month, schedule.start.day);
        final ed = DateTime.utc(
            schedule.end.year, schedule.end.month, schedule.end.day);
        final visStart = sd.isAfter(weekSun) ? sd : weekSun;
        final visEnd = ed.isBefore(weekSat) ? ed : weekSat;

        int assignedLane = -1;
        for (int i = 0; i < lanes.length; i++) {
          bool conflict = false;
          for (final existing in lanes[i]) {
            final exS = DateTime.utc(
                existing.start.year, existing.start.month, existing.start.day);
            final exE = DateTime.utc(
                existing.end.year, existing.end.month, existing.end.day);
            final exVS = exS.isAfter(weekSun) ? exS : weekSun;
            final exVE = exE.isBefore(weekSat) ? exE : weekSat;
            if (!visEnd.isBefore(exVS) && !visStart.isAfter(exVE)) {
              conflict = true;
              break;
            }
          }
          if (!conflict) {
            assignedLane = i;
            break;
          }
        }

        if (assignedLane == -1) {
          assignedLane = lanes.length;
          lanes.add([]);
        }
        lanes[assignedLane].add(schedule);
        assignments[schedule] = assignedLane;
      }

      _weekLaneMap[weekSun] = assignments;
      _weekMaxLane[weekSun] = assignments.values.isEmpty
          ? -1
          : assignments.values.fold(-1, (a, b) => a > b ? a : b);
    }
  }

  /// 해당 날짜에 걸치는 모든 일정 (공휴일 포함)
  List<_Schedule> _getSchedulesForDay(DateTime day) {
    return _displaySchedules.where((s) => s.coversDay(day)).toList();
  }

  // ─── 가계부 ──────────────────────────────────────────────────────────────────

  /// 지출을 어느 날에 셀지 — **일정의 시작일**. 기간 일정의 금액이 날마다 중복으로
  /// 잡히지 않게, 그리고 서버 월 집계(GroupLedgerResponse)와 같은 기준이 되도록.
  int _dayExpenseTotal(DateTime day) {
    return _schedules
        .where((s) => s.hasExpense && s.isStartDay(day))
        .fold(0, (sum, s) => sum + s.expenseTotal);
  }

  /// 지금 보고 있는 달의 총 지출.
  ///
  /// 멤버 필터가 켜져 있으면 걸러진 목록(`_schedules`)을 그대로 합산한다 —
  /// 화면에 안 보이는 금액이 총액에만 들어가면 숫자가 안 맞는 것처럼 보인다.
  /// 그래서 필터 상태에 따라 전체 가계부 화면의 월 총액과 다를 수 있다.
  int get _monthExpenseTotal {
    return _schedules
        .where((s) =>
            s.hasExpense &&
            s.start.year == _focusedDay.year &&
            s.start.month == _focusedDay.month)
        .fold(0, (sum, s) => sum + s.expenseTotal);
  }

  void _toggleLedgerMode() {
    setState(() {
      _ledgerMode = !_ledgerMode;
      // 켤 때 선택 강조를 풀어 금액 칸이 파란 원에 가려지지 않게 한다.
      if (_ledgerMode) _selectedDay = null;
    });
  }

  /// eventLoader용 (TableCalendar에 전달)
  List<dynamic> _eventLoader(DateTime day) {
    return _getSchedulesForDay(day);
  }

  /// 제목 탭 → 달 선택 시트. 가계부와 같은 시트를 쓴다.
  ///
  /// 일정은 '기록 있는 달'이라는 개념이 없으므로 제한 없이 2020~2030 을 전부 연다
  /// (예전 `showDatePicker` 의 firstDate~lastDate 와 같은 범위).
  void _showMonthPicker() async {
    final picked = await showMonthPickerSheet(
      context,
      selected: _focusedDay,
      firstYear: 2020,
      lastYear: 2030,
      title: '어느 달로 갈까요',
    );
    if (picked != null) {
      _changeMonth(picked);
    }
  }

  void _showDayDetail(DateTime day) {
    // 공휴일도 상세 시트에 함께 노출(읽기 전용 — 수정/삭제 불가).
    final userSchedules = _getSchedulesForDay(day);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _DayDetailBottomSheet(
        day: day,
        schedules: userSchedules,
        onAddSchedule: () async {
          Navigator.of(context).pop();
          await Navigator.of(context).pushNamed(
            '/add-schedule',
            arguments: {'date': day.toIso8601String()},
          );
          _loadSchedules();
        },
        onScheduleTap: (id) async {
          Navigator.of(context).pop();
          await Navigator.of(context).pushNamed(
            '/schedule-detail',
            arguments: id,
          );
          _loadSchedules();
        },
      ),
    ).then((_) {
      setState(() => _selectedDay = null);
    });
  }

  // ─── 월 달력 칸 치수 ─────────────────────────────────────────────────────────
  // 한 칸 = 날짜(22) + 일정 3줄(줄당 15) + "+N"(12) = 79 → 최소 칸 높이 80.
  // 2.6.1 에서 칸 높이에 맞춰 줄 수를 줄였더니(칸이 작으면 1줄) 일정이 2개만 돼도
  // "+1" 로 숨어 불편했다. 그래서 줄 수는 3줄로 고정하고 막대를 슬림하게 줄여
  // 보통 폰에서도 3개가 다 보이게 한다. 4번째부터 "+N".
  static const int _monthMaxEvents = 3;
  static const double _monthDateHeight = 22;
  static const double _monthBarHeight = 14; // + 위 여백 1 = 줄 높이 15
  static const double _monthRowHeight = _monthBarHeight + 1;
  static const double _monthMoreHeight = 12;
  static const double _monthMinCellHeight = 80;

  Widget _buildDayCell(
    DateTime day,
    double rowHeight,
    double cellWidth, {
    Color? circleBg,
    required Color textColor,
    bool isOutside = false,
    bool squareHighlight = false,
  }) {
    final holidayName = isOutside ? null : _getHolidayName(day);
    final dayTextColor = (holidayName != null && circleBg == null)
        ? AppColors.eventHoliday
        : textColor;

    // 하이브리드 배치(테트리스):
    //  · 멀티데이 일정 = 주(週) 고정 레인(_weekLaneMap) 위치 그대로 → 인접 날과 같은
    //    행을 유지해 한 줄로 쭉 이어지고 제목도 구간당 한 번만 뜬다.
    //  · 단일 일정 = 그 날 비어 있는 가장 낮은 행부터 채워(컴팩션) 한산한 날에
    //    허위 "+N" 이 생기지 않게 한다.
    // 일정은 항상 3줄까지 보이고 4번째부터 "+N"(치수는 _monthMaxEvents 위 주석).
    const int maxEvents = _monthMaxEvents;
    final weekSun = _weekSunday(day);
    final weekLane = isOutside
        ? <_Schedule, int>{}
        : (_weekLaneMap[weekSun] ?? <_Schedule, int>{});
    final dayEvents = isOutside ? <_Schedule>[] : _getSchedulesForDay(day);

    final Map<int, _Schedule> rowToSchedule = {};
    int hiddenCount = 0;
    // 1) 멀티데이 — 주 고정 레인에 배치(표시 범위를 벗어난 레인은 숨김).
    for (final s in dayEvents.where((s) => s.isMultiDay)) {
      final lane = weekLane[s];
      if (lane != null &&
          lane < maxEvents &&
          !rowToSchedule.containsKey(lane)) {
        rowToSchedule[lane] = s;
      } else {
        hiddenCount++;
      }
    }
    // 2) 단일 일정 — 비어 있는 가장 낮은 행부터 채움.
    final singles = dayEvents.where((s) => !s.isMultiDay).toList()
      ..sort(_rowCompare);
    for (final s in singles) {
      int placed = -1;
      for (int r = 0; r < maxEvents; r++) {
        if (!rowToSchedule.containsKey(r)) {
          placed = r;
          break;
        }
      }
      if (placed >= 0) {
        rowToSchedule[placed] = s;
      } else {
        hiddenCount++;
      }
    }
    final bool hasOverflow = hiddenCount > 0;

    return SizedBox(
      height: rowHeight,
      child: Column(
        children: [
          const SizedBox(height: 1),
          if (circleBg != null)
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: circleBg,
                shape: squareHighlight ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: squareHighlight ? BorderRadius.circular(7) : null,
              ),
              child: Center(
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: textColor,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 20,
              child: Center(
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                    color: dayTextColor,
                  ),
                ),
              ),
            ),
          const SizedBox(height: _monthDateHeight - 21),
          // 가계부 모드 — 일정 막대를 전부 걷어내고 그날 쓴 금액만 남긴다.
          if (_ledgerMode)
            _buildDayAmount(day, isOutside: isOutside)
          else ...[
            // 행별 이벤트 pill — 모든 셀이 동일한 3행 구조라 같은 레인의 멀티데이
            // 막대가 인접 셀과 정확히 같은 높이에서 맞닿는다. 빈 행은 placeholder.
            for (int row = 0; row < maxEvents; row++)
              rowToSchedule[row] != null
                  ? _buildMonthEventPill(
                      day,
                      rowToSchedule[row]!,
                      cellWidth,
                      barHeight: _monthBarHeight,
                      fontSize: 10,
                    )
                  : const SizedBox(height: _monthRowHeight),
            // 오버플로우: 4번째부터 숨기고 "…"로 남은 개수 표시
            if (hasOverflow) _buildMorePill(hiddenCount),
          ],
        ],
      ),
    );
  }

  /// 가계부 모드의 날짜 칸 내용 — 그날 쓴 금액 칩. 지출이 없는 날은 비워 둔다.
  ///
  /// 칸 폭이 화면의 7분의 1이라 원 단위를 그대로 쓰면 무조건 잘린다.
  /// 그래서 만/억으로 줄인 표기(formatAmountCompact)를 쓰고, 정확한 금액은
  /// 날짜를 눌러 여는 상세 시트에서 보여준다.
  Widget _buildDayAmount(DateTime day, {required bool isOutside}) {
    if (isOutside) return const SizedBox(height: 18);
    final amount = _dayExpenseTotal(day);
    if (amount == 0) return const SizedBox(height: 18);
    return Container(
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          formatAmountCompact(amount),
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w800,
            fontSize: 11,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildMorePill(int count) {
    return Container(
      height: _monthMoreHeight,
      alignment: Alignment.center,
      child: Text(
        '+$count',
        style: const TextStyle(
          fontFamily: 'Pretendard',
          fontWeight: FontWeight.w700,
          fontSize: 10,
          height: 1.1,
          color: AppColors.gray500,
        ),
      ),
    );
  }

  /// 현재 주(row) 내에서 이벤트가 차지하는 셀 수와 시작 오프셋 계산
  ///
  /// [month] 를 주면 그 달 밖 날짜(앞뒤 회색 칸)는 구간에서 뺀다. 월 달력은 회색 칸에
  /// 일정을 그리지 않아서, 빼지 않으면 30~다음 달 1일 일정의 제목이 3칸 기준으로
  /// 가운데 정렬돼 보이는 2칸에서 잘렸다.
  ({int span, int offsetFromStart}) _rowSpanInfo(
      DateTime day, _Schedule schedule,
      {DateTime? month}) {
    final d = DateTime.utc(day.year, day.month, day.day);
    final s = DateTime.utc(
        schedule.start.year, schedule.start.month, schedule.start.day);
    final e =
        DateTime.utc(schedule.end.year, schedule.end.month, schedule.end.day);

    // 이번 주 일요일~토요일
    final rowSunday = d.subtract(Duration(days: d.weekday % 7));
    final rowSaturday = rowSunday.add(const Duration(days: 6));
    // 월 달력이면 회색 칸(다른 달)은 구간에서 뺀다.
    final monthFirst =
        month == null ? null : DateTime.utc(month.year, month.month, 1);
    final monthLast =
        month == null ? null : DateTime.utc(month.year, month.month + 1, 0);
    final lo = (monthFirst != null && monthFirst.isAfter(rowSunday))
        ? monthFirst
        : rowSunday;
    final hi = (monthLast != null && monthLast.isBefore(rowSaturday))
        ? monthLast
        : rowSaturday;

    // 이번 주 내 실제 보이는 구간
    final visStart = s.isAfter(lo) ? s : lo;
    final visEnd = e.isBefore(hi) ? e : hi;

    final span = visEnd.difference(visStart).inDays + 1; // 셀 수
    final offsetFromStart = d.difference(visStart).inDays; // 현재 셀이 구간 시작에서 몇 번째
    return (span: span, offsetFromStart: offsetFromStart);
  }

  /// 일정 제목을 최대 [max] 자로 줄이고 넘치면 '…' 을 붙인다(멀티데이 라벨용).
  static String _clampTitle(String s, int max) {
    final runes = s.runes.toList();
    if (runes.length <= max) return s;
    return '${String.fromCharCodes(runes.take(max))}…';
  }

  Widget _buildEventPill(
    DateTime day,
    _Schedule schedule,
    double cellWidth, {
    double barHeight = 17,
    double fontSize = 11,
  }) {
    final color = schedule.color;
    final isStart = schedule.isStartDay(day);
    final isEnd = schedule.isEndDay(day);
    final isMulti = schedule.isMultiDay;

    // 가독성: 막대는 일정 색을 '진하게'(solid) 깔고 글자는 흰색 볼드로 통일한다.
    // 공휴일만 예외 — 연한 배경 + 빨간 글자를 유지한다.
    final isHoliday = schedule.isHoliday;
    final bg = isHoliday ? color.withValues(alpha: 0.15) : color;
    final fg = isHoliday ? color : AppColors.white;

    // 단일 일정 — 둥근 pill
    if (!isMulti) {
      return Container(
        height: barHeight,
        margin: const EdgeInsets.only(top: 1, left: 2, right: 2),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
        ),
        alignment: Alignment.center,
        child: Text(
          schedule.title,
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
            color: fg,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
      );
    }

    // 다일 일정 — 연결 바
    final isRowStart = day.weekday == DateTime.sunday;
    final isRowEnd = day.weekday == DateTime.saturday;

    final roundLeft = isStart || isRowStart;
    final roundRight = isEnd || isRowEnd;

    final info = _rowSpanInfo(day, schedule);

    // 배경 바 (모든 셀에 그려짐)
    final barDecoration = BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.horizontal(
        left: roundLeft ? const Radius.circular(4) : Radius.zero,
        right: roundRight ? const Radius.circular(4) : Radius.zero,
      ),
    );

    // 시작 셀에서만 전체 span 너비의 텍스트를 overflow로 렌더링
    final isVisibleStart = isStart || isRowStart;
    if (isVisibleStart) {
      // 전체 바 너비 = 셀 너비 × span - 좌우 margin 보정
      final totalBarWidth =
          cellWidth * info.span - (roundLeft ? 2 : 0) - (roundRight ? 2 : 0);
      return Container(
        height: barHeight,
        margin: EdgeInsets.only(
          top: 1,
          left: roundLeft ? 2 : 0,
          right: roundRight ? 2 : 0,
        ),
        decoration: barDecoration,
        child: OverflowBox(
          maxWidth: totalBarWidth,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: totalBarWidth,
            child: Center(
              child: Text(
                _clampTitle(schedule.title, 7),
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w700,
                  fontSize: fontSize,
                  color: fg,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ),
        ),
      );
    }

    // 나머지 셀 — 배경만
    return Container(
      height: barHeight,
      margin: EdgeInsets.only(
        top: 1,
        left: roundLeft ? 2 : 0,
        right: roundRight ? 2 : 0,
      ),
      decoration: barDecoration,
    );
  }

  /// 월 뷰 전용 pill — 날짜별 컴팩션 행에 맞춰 '셀 단위'로 그린다.
  /// 멀티데이는 셀마다 자기 세그먼트를 그리며, 인접한 날과 같은 행이면 이어진 막대처럼 보인다.
  Widget _buildMonthEventPill(
    DateTime day,
    _Schedule schedule,
    double cellWidth, {
    double barHeight = 17,
    double fontSize = 11,
  }) {
    final color = schedule.color;
    // 막대는 진한 색 배경 + 흰색 볼드 글자로 통일(공휴일만 연한 배경 + 빨간 글자).
    final isHoliday = schedule.isHoliday;
    final bg = isHoliday ? color.withValues(alpha: 0.15) : color;
    final fg = isHoliday ? color : AppColors.white;

    if (!schedule.isMultiDay) {
      return Container(
        height: barHeight,
        margin: const EdgeInsets.only(top: 1, left: 2, right: 2),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
        ),
        alignment: Alignment.center,
        child: Text(
          schedule.title,
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
            color: fg,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
      );
    }

    // 멀티데이 — 주 고정 레인이라 같은 주 안 인접 날들은 같은 행 → 막대가 이어진다.
    // 구간(run)은 일정의 시작/끝일 또는 주 경계(일/토)에서만 끊긴다.
    // 따라서 토→일로 넘어가면 토에서 한 번 끊기고 일에서 새 구간이 시작돼 제목이
    // 주마다 한 번씩 표시된다.
    final bool isSunday = day.weekday == DateTime.sunday;
    final bool isSaturday = day.weekday == DateTime.saturday;
    // 달의 첫날·마지막 날도 구간 끝(회색 칸엔 막대를 안 그리므로 둥글게 닫는다).
    final bool isMonthFirst = day.day == 1;
    final bool isMonthLast =
        DateTime(day.year, day.month, day.day + 1).month != day.month;
    final bool runStart = schedule.isStartDay(day) || isSunday || isMonthFirst;
    final bool runEnd = schedule.isEndDay(day) || isSaturday || isMonthLast;

    // 제목은 '구간(run) 전체 폭'에 가운데 정렬하되, 셀마다 자기 위치의 슬라이스만
    // 클립해 그린다. 이렇게 해야 글자가 옆 칸으로 넘쳐 다음 칸 막대에 가려지지 않고,
    // 인접 칸들의 조각이 모여 하나의 가운데 정렬된 제목으로 보인다.
    //
    // 핵심: 슬라이스 정렬은 '셀 전체 폭(cellWidth)' 기준으로 계산한다. 막대 배경에
    // 준 바깥 여백(둥근 모서리용 2px)을 OverflowBox 가 같이 먹으면 칸마다 기준 폭이
    // 달라져 2일(2칸)짜리에서 가운데 글자가 어긋나 깨졌다. 그래서 배경 막대(여백·
    // 둥근 모서리)와 제목 레이어(여백 없는 셀 전체 폭)를 Stack 으로 분리한다.
    final info = _rowSpanInfo(day, schedule,
        month: _focusedDay); // span=구간 칸 수, offset=이 칸의 위치
    final int n = info.span;
    final int k = info.offsetFromStart;
    final double alignX = n <= 1 ? 0.0 : (2 * k / (n - 1) - 1);
    final double fullWidth = cellWidth * n;

    return SizedBox(
      height: barHeight + 1,
      child: Stack(
        children: [
          // 배경 막대 — 구간 바깥 가장자리만 둥글게 + 여백.
          Container(
            height: barHeight,
            margin: EdgeInsets.only(
              top: 1,
              left: runStart ? 2 : 0,
              right: runEnd ? 2 : 0,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.horizontal(
                left: runStart ? const Radius.circular(4) : Radius.zero,
                right: runEnd ? const Radius.circular(4) : Radius.zero,
              ),
            ),
          ),
          // 제목 슬라이스 — 셀 전체 폭 기준이라 칸 사이 글자가 어긋나지 않는다.
          Positioned(
            top: 1,
            left: 0,
            right: 0,
            height: barHeight,
            child: ClipRect(
              child: OverflowBox(
                maxWidth: fullWidth,
                alignment: Alignment(alignX, 0),
                child: SizedBox(
                  width: fullWidth,
                  height: barHeight,
                  child: Center(
                    child: Text(
                      _clampTitle(schedule.title, 7),
                      textAlign: TextAlign.center,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Pretendard',
                        fontWeight: FontWeight.w700,
                        fontSize: fontSize,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 공통 네비게이션 ──────────────────────────────────────────────────────────
  Future<void> _openDetail(String? id) async {
    if (id == null) return;
    await Navigator.of(context).pushNamed('/schedule-detail', arguments: id);
    _loadSchedules();
  }

  /// '오늘' 옆 가계부 토글.
  ///
  /// 켜지면 칩이 그대로 이번 달 총 지출 표시로 바뀐다 — 버튼과 금액을 따로 두면
  /// 좁은 줄에 요소가 하나 더 늘고, "이 버튼을 켜서 나온 숫자"라는 연결도 흐려진다.
  /// 금액은 축약 표기(만/억)를 쓴다. 정확한 값은 전체 가계부 화면에서 본다.
  Widget _buildLedgerToggle() {
    final on = _ledgerMode;
    final total = on ? _monthExpenseTotal : 0;
    return Material(
      color: on ? AppColors.primary : AppColors.gray50,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: _toggleLedgerMode,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 15,
                color: on ? AppColors.white : AppColors.gray600,
              ),
              const SizedBox(width: 5),
              Text(
                on ? '${formatAmountCompact(total)}원' : '가계부',
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: on ? AppColors.white : AppColors.gray600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── 뷰 토글 (월/주) ─────────────────────────────────────────────────────────
  Widget _buildViewToggle() {
    Widget seg(String label, _CalView v) {
      final active = _view == v;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() {
            _view = v;
            // 월로 돌아올 때 선택 강조(빨간 원)가 남지 않도록 초기화.
            _selectedDay = null;
          }),
          child: Container(
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: active
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
                color: active ? AppColors.primary : AppColors.gray500,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: AppColors.gray50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            seg('월', _CalView.month),
            seg('주', _CalView.week),
          ],
        ),
      ),
    );
  }

  // ─── 멤버 필터 ────────────────────────────────────────────────────────────────
  Widget _buildMemberFilter() {
    if (_members.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 46,
      padding: const EdgeInsets.only(bottom: 6),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _allChip(),
          const SizedBox(width: 8),
          for (final m in _members) ...[
            _memberAvatar(m),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _allChip() {
    final active = _memberFilter.isEmpty;
    return GestureDetector(
      onTap: _clearMemberFilter,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.gray50,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '전체',
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: active ? AppColors.white : AppColors.gray500,
          ),
        ),
      ),
    );
  }

  Widget _memberAvatar(Membership m) {
    final selected = _memberFilter.contains(m.userId);
    final dimmed = _memberFilter.isNotEmpty && !selected;
    final color = _memberColors[m.userId] ?? AppColors.primary;
    return GestureDetector(
      onTap: () => _toggleMemberFilter(m.userId),
      child: Opacity(
        opacity: dimmed ? 0.4 : 1,
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? color : AppColors.white,
                  width: selected ? 2 : 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: m.profileImage != null && m.profileImage!.isNotEmpty
                  ? Image.network(
                      m.profileImage!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _avatarInitial(m.name, color),
                    )
                  : _avatarInitial(m.name, color),
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              Text(
                m.name,
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _avatarInitial(String name, Color color) {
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

  // ─── 주 뷰 — 7일 컬럼 ─────────────────────────────────────────────────────────
  Widget _buildWeekView(BoxConstraints constraints) {
    final weekSun = _weekSunday(_focusedDay);
    final days = List.generate(7, (i) => weekSun.add(Duration(days: i)));
    const labels = ['일', '월', '화', '수', '목', '금', '토'];
    // 월 뷰와 동일한 셀 폭(maxWidth/7)이어야 멀티데이 연결 바의 span 계산이 맞다.
    final cellWidth = constraints.maxWidth / 7;

    Color dayColor(DateTime d) => d.weekday == DateTime.saturday
        ? AppColors.blue
        : d.weekday == DateTime.sunday
            ? AppColors.primary
            : AppColors.gray900;

    bool isToday(DateTime d) {
      final n = DateTime.now();
      return d.year == n.year && d.month == n.month && d.day == n.day;
    }

    Widget header(DateTime d) {
      final today = isToday(d);
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _showDayDetail(d),
          child: Column(
            children: [
              Text(
                labels[d.weekday % 7],
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  color: dayColor(d).withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: today ? AppColors.primary : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${d.day}',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: today ? AppColors.white : dayColor(d),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 이 주의 레인 배정 — 월 뷰와 '같은' 데이터(_weekLaneMap)를 그대로 사용한다.
    // 그래야 26~29처럼 여러 날 걸친 일정이 월 뷰와 동일하게 한 줄로 쭉 이어진다.
    final laneAssignments = _weekLaneMap[weekSun] ?? <_Schedule, int>{};
    final weekMax = _weekMaxLane[weekSun] ?? -1;

    // 날짜별 (레인 → 일정) 매핑. 한 날의 같은 레인에는 하나의 일정만 온다.
    final Map<DateTime, Map<int, _Schedule>> laneToScheduleByDay = {
      for (final d in days)
        d: {
          for (final s in _getSchedulesForDay(d))
            if (laneAssignments[s] != null) laneAssignments[s]!: s,
        },
    };

    const barHeight = 20.0;
    const rowHeight = barHeight + 5; // 바 + 줄 간격

    // 가로 한 줄(레인)을 7개 셀로 그린다. 멀티데이는 시작 셀에서 span 만큼 늘어난
    // 연결 바(_buildEventPill)가 되고, 단일 일정은 그 칸의 pill 이 된다 — 월 뷰와 동일.
    Widget laneRow(int lane) {
      return SizedBox(
        height: rowHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final d in days)
              SizedBox(
                width: cellWidth,
                child: () {
                  final s = laneToScheduleByDay[d]?[lane];
                  if (s == null) return const SizedBox.shrink();
                  final pill = _buildEventPill(
                    d,
                    s,
                    cellWidth,
                    barHeight: barHeight,
                    fontSize: 11,
                  );
                  // 공휴일은 서버 상세가 없으므로 그 날의 상세 시트(읽기 전용)를 연다.
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        s.isHoliday ? _showDayDetail(d) : _openDetail(s.id),
                    child: pill,
                  );
                }(),
              ),
          ],
        ),
      );
    }

    // 가계부 모드 — 월 뷰와 같은 규칙으로 레인 대신 금액 한 줄만 그린다.
    if (_ledgerMode) {
      final weekTotal =
          days.fold<int>(0, (sum, d) => sum + _dayExpenseTotal(d));
      return Column(
        children: [
          Row(children: days.map(header).toList()),
          const SizedBox(height: 6),
          const Divider(height: 1, color: AppColors.gray100),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final d in days)
                SizedBox(
                  width: cellWidth,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showDayDetail(d),
                    child: _buildDayAmount(d, isOutside: false),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '이번 주에 쓴 돈',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.gray500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatWon(weekTotal),
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                      color: AppColors.ledgerInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(children: days.map(header).toList()),
        const SizedBox(height: 6),
        const Divider(height: 1, color: AppColors.gray100),
        const SizedBox(height: 4),
        Expanded(
          child: weekMax < 0
              ? const Center(
                  child: Text(
                    '이번 주 일정이 없어요',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      color: AppColors.gray400,
                    ),
                  ),
                )
              : SingleChildScrollView(
                  child: Column(
                    children: [
                      for (int lane = 0; lane <= weekMax; lane++) laneRow(lane),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  // ─── 검색 ────────────────────────────────────────────────────────────────────
  void _showSearch() {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: DraggableScrollableSheet(
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (context, scrollController) {
              return StatefulBuilder(
                builder: (context, setSheetState) {
                  final q = controller.text.trim().toLowerCase();
                  final results = q.isEmpty
                      ? <_Schedule>[]
                      : _allSchedules
                          .where((s) =>
                              !s.isHidden && s.title.toLowerCase().contains(q))
                          .toList();
                  return Container(
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 12),
                        Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.gray200,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                          child: TextField(
                            controller: controller,
                            autofocus: true,
                            onChanged: (_) => setSheetState(() {}),
                            style: const TextStyle(
                              fontFamily: 'Pretendard',
                              fontSize: 15,
                              color: AppColors.gray900,
                            ),
                            decoration: InputDecoration(
                              hintText: '일정 제목 검색',
                              hintStyle: const TextStyle(
                                fontFamily: 'Pretendard',
                                fontSize: 15,
                                color: AppColors.gray400,
                              ),
                              prefixIcon: const Icon(Icons.search,
                                  size: 20, color: AppColors.gray500),
                              filled: true,
                              fillColor: AppColors.gray50,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 0),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: q.isEmpty
                              ? const Center(
                                  child: Text(
                                    '이번 달 일정에서 검색해요',
                                    style: TextStyle(
                                      fontFamily: 'Pretendard',
                                      fontSize: 13,
                                      color: AppColors.gray400,
                                    ),
                                  ),
                                )
                              : results.isEmpty
                                  ? const Center(
                                      child: Text(
                                        '검색 결과가 없어요',
                                        style: TextStyle(
                                          fontFamily: 'Pretendard',
                                          fontSize: 13,
                                          color: AppColors.gray400,
                                        ),
                                      ),
                                    )
                                  : ListView.builder(
                                      controller: scrollController,
                                      padding: const EdgeInsets.fromLTRB(
                                          20, 0, 20, 24),
                                      itemCount: results.length,
                                      itemBuilder: (context, i) =>
                                          _searchResultRow(results[i]),
                                    ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    ).whenComplete(controller.dispose);
  }

  Widget _searchResultRow(_Schedule s) {
    final dateText = s.isMultiDay
        ? '${s.start.month}/${s.start.day} - ${s.end.month}/${s.end.day}'
        : '${s.start.month}월 ${s.start.day}일 · ${s.time ?? '종일'}';
    return GestureDetector(
      onTap: () {
        Navigator.of(context).pop();
        _openDetail(s.id);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gray100),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 40,
              decoration: BoxDecoration(
                color: s.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.title,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.gray900,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dateText,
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
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: WinterSafeArea(
        child: Column(
          children: [
            // 헤더 - 제목 "우리 약속" + 우측 아이콘
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  const Text(
                    '우리 약속',
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      letterSpacing: -0.4,
                      color: AppColors.gray900,
                    ),
                  ),
                  const Spacer(),
                  HeaderIconButton(
                      icon: Icons.search_rounded,
                      tooltip: '검색',
                      onTap: _showSearch),
                  // 전체 가계부 — 이번 달만 보는 캘린더와 달리 그룹 누적까지 본다.
                  HeaderIconButton(
                    icon: Icons.account_balance_wallet_outlined,
                    tooltip: '가계부',
                    onTap: () => Navigator.of(context).pushNamed('/ledger'),
                  ),
                  const SizedBox(width: 4),
                  const NotificationBellIcon(),
                  const SizedBox(width: 4),
                  HeaderIconButton(
                    icon: Icons.settings_outlined,
                    tooltip: '설정',
                    onTap: () => Navigator.of(context).pushNamed('/my-page'),
                  ),
                ],
              ),
            ),
            // 날짜 네비게이션 — 좌측 월 이동 + 우측 '오늘' 칩
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: [
                  // 월 이동 묶음을 Expanded 로 감싸 남는 가로 공간을 통째로 가져간다.
                  // Spacer 와 나란히 두면 둘 다 flex=1 이라 여유 공간을 반씩 나눠 갖고,
                  // 그 절반이 라벨 폭보다 좁아지면 "2026년 …" 으로 잘려버린다.
                  Expanded(
                    child: Row(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _changeMonth(DateTime(
                            _focusedDay.year,
                            _focusedDay.month - 1,
                          )),
                          child: const Icon(
                            Icons.chevron_left,
                            size: 22,
                            color: AppColors.gray500,
                          ),
                        ),
                        const SizedBox(width: 6),
                        // 가계부 모드에선 우측에 금액 칩이 하나 더 붙는다. 좁은 기기에서
                        // 이 줄이 넘치지 않도록, 정말 자리가 없을 때만 라벨이 줄어든다.
                        Flexible(
                          child: GestureDetector(
                            onTap: () => _showMonthPicker(),
                            child: Text(
                              '${_focusedDay.year}년 ${_focusedDay.month}월',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Pretendard',
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                                color: AppColors.gray900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _changeMonth(DateTime(
                            _focusedDay.year,
                            _focusedDay.month + 1,
                          )),
                          child: const Icon(
                            Icons.chevron_right,
                            size: 22,
                            color: AppColors.gray500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _goToday,
                      child: Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        child: Text(
                          '오늘',
                          style: TextStyle(
                            fontFamily: 'Pretendard',
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildLedgerToggle(),
                ],
              ),
            ),
            // 뷰 토글 (월/주/일) + 멤버 필터
            _buildViewToggle(),
            // 배너 광고 — 월/주 탭과 멤버 필터(전체) 사이.
            const AdBanner(),
            _buildMemberFilter(),
            // 본문 — 월/주/일 뷰 전환
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                padding: const EdgeInsets.only(top: 10),
                clipBehavior: Clip.antiAlias,
                decoration: softCard(radius: 24),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (_view == _CalView.week) {
                      return _buildWeekView(constraints);
                    }
                    // 6주를 가용 높이로 나눈다. 일정 3줄 + "+N" 이 들어가는 80 보다 작아지는
                    // 아주 작은 화면만 세로 스크롤.
                    final rowHeight = ((constraints.maxHeight - 24) / 6)
                        .clamp(_monthMinCellHeight, 160.0);
                    final cellWidth = constraints.maxWidth / 7;
                    final monthCalendar = TableCalendar(
                      firstDay: DateTime.utc(2020, 1, 1),
                      lastDay: DateTime.utc(2030, 12, 31),
                      focusedDay: _focusedDay,
                      startingDayOfWeek: StartingDayOfWeek.sunday,
                      // 세로 스크롤 래퍼와 충돌하지 않도록 가로 스와이프만 허용.
                      availableGestures: AvailableGestures.horizontalSwipe,
                      selectedDayPredicate: (day) =>
                          isSameDay(_selectedDay, day),
                      eventLoader: _eventLoader,
                      calendarFormat: CalendarFormat.month,
                      headerVisible: false,
                      daysOfWeekHeight: 24,
                      rowHeight: rowHeight,
                      calendarStyle: CalendarStyle(
                        selectedDecoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        selectedTextStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.white,
                        ),
                        todayDecoration: BoxDecoration(),
                        todayTextStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.white,
                        ),
                        defaultTextStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w400,
                          fontSize: 13,
                          color: AppColors.gray900,
                        ),
                        weekendTextStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w400,
                          fontSize: 13,
                          color: AppColors.primary,
                        ),
                        outsideTextStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w400,
                          fontSize: 13,
                          color: AppColors.gray300,
                        ),
                        markersMaxCount: 2,
                        cellAlignment: Alignment.topCenter,
                        cellMargin: EdgeInsets.zero,
                        cellPadding: EdgeInsets.zero,
                      ),
                      daysOfWeekStyle: const DaysOfWeekStyle(
                        weekdayStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w400,
                          fontSize: 11,
                          color: AppColors.gray500,
                        ),
                        weekendStyle: TextStyle(
                          fontFamily: 'Pretendard',
                          fontWeight: FontWeight.w400,
                          fontSize: 11,
                          color: AppColors.gray500,
                        ),
                      ),
                      calendarBuilders: CalendarBuilders(
                        dowBuilder: (context, day) {
                          const labels = ['월', '화', '수', '목', '금', '토', '일'];
                          final color = day.weekday == DateTime.saturday
                              ? AppColors.blue
                              : day.weekday == DateTime.sunday
                                  ? AppColors.primary
                                  : AppColors.gray500;
                          return Center(
                            child: Text(
                              labels[day.weekday - 1],
                              style: TextStyle(
                                fontFamily: 'Pretendard',
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                                color: color,
                              ),
                            ),
                          );
                        },
                        defaultBuilder: (context, day, focusedDay) {
                          final textColor = day.weekday == DateTime.saturday
                              ? AppColors.blue
                              : day.weekday == DateTime.sunday
                                  ? AppColors.primary
                                  : AppColors.gray900;
                          return _buildDayCell(
                            day,
                            rowHeight,
                            cellWidth,
                            textColor: textColor,
                          );
                        },
                        todayBuilder: (context, day, focusedDay) {
                          // 오늘 = coral 라운드 스퀘어 강조 (기존 검정 원에서 변경).
                          return _buildDayCell(
                            day,
                            rowHeight,
                            cellWidth,
                            circleBg: AppColors.primary,
                            textColor: AppColors.white,
                            squareHighlight: true,
                          );
                        },
                        selectedBuilder: (context, day, focusedDay) {
                          return _buildDayCell(
                            day,
                            rowHeight,
                            cellWidth,
                            circleBg: AppColors.primary,
                            textColor: AppColors.white,
                          );
                        },
                        outsideBuilder: (context, day, focusedDay) {
                          return _buildDayCell(
                            day,
                            rowHeight,
                            cellWidth,
                            textColor: AppColors.gray300,
                            isOutside: true,
                          );
                        },
                        markerBuilder: (context, day, events) {
                          return const SizedBox.shrink();
                        },
                      ),
                      onDaySelected: (selectedDay, focusedDay) {
                        setState(() {
                          _selectedDay = selectedDay;
                          _focusedDay = focusedDay;
                        });
                        _showDayDetail(selectedDay);
                      },
                      onPageChanged: (focusedDay) {
                        // 가로 스와이프로 달이 바뀌면 해당 월 일정을 다시 불러온다.
                        // (예전엔 _focusedDay 만 갱신하고 재조회를 안 해, 스와이프로 이동한
                        //  달엔 일정이 안 뜨다가 다른 화면을 갔다 와야 보이던 버그가 있었다.)
                        final monthChanged =
                            focusedDay.year != _focusedDay.year ||
                                focusedDay.month != _focusedDay.month;
                        setState(() => _focusedDay = focusedDay);
                        if (monthChanged) _loadSchedules();
                      },
                    );
                    // 셀을 키웠을 때 6주가 화면보다 길어지면 세로 스크롤로 처리.
                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: monthCalendar,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 1),
    );
  }
}

class _DayDetailBottomSheet extends StatelessWidget {
  final DateTime day;
  final List<_Schedule> schedules;
  final VoidCallback onAddSchedule;
  final ValueChanged<String?> onScheduleTap;

  const _DayDetailBottomSheet({
    required this.day,
    required this.schedules,
    required this.onAddSchedule,
    required this.onScheduleTap,
  });

  String _formatDayLabel(DateTime day) {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final weekday = weekdays[day.weekday - 1];
    return '${day.month}월 ${day.day}일 $weekday요일';
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        final sorted = _timelineSorted;
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.gray200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatDayLabel(day),
                          style: const TextStyle(
                            fontFamily: 'Pretendard',
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: AppColors.gray900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '일정 ${schedules.length}개',
                          style: const TextStyle(
                            fontFamily: 'Pretendard',
                            fontWeight: FontWeight.w400,
                            fontSize: 13,
                            color: AppColors.gray500,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: onAddSchedule,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add,
                          color: AppColors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: schedules.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        controller: scrollController,
                        padding: EdgeInsets.only(
                          left: 20,
                          right: 24,
                          bottom: MediaQuery.of(context).padding.bottom + 16,
                        ),
                        itemCount: sorted.length,
                        itemBuilder: (context, index) =>
                            _buildTimelineItem(sorted[index]),
                      ),
              ),
              // 시트 하단 고정 배너 광고.
              const AdBanner(padding: EdgeInsets.only(top: 4, bottom: 4)),
              SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          ),
        );
      },
    );
  }

  /// 종일/다일 일정을 상단에, 시간 일정을 시간순으로 정렬.
  List<_Schedule> get _timelineSorted {
    final list = [...schedules];
    list.sort((a, b) {
      final at = (a.allDay || a.isMultiDay) ? -1 : a.sortMinutes;
      final bt = (b.allDay || b.isMultiDay) ? -1 : b.sortMinutes;
      if (at != bt) return at.compareTo(bt);
      return a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  /// 타임라인 한 줄 — 좌측 시간 레일 + 우측 이벤트 카드.
  Widget _buildTimelineItem(_Schedule schedule) {
    final railTop =
        (schedule.allDay || schedule.isMultiDay) ? '종일' : schedule.railLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                railTop,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Pretendard',
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  color: schedule.color,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(child: _buildEventCard(schedule)),
        ],
      ),
    );
  }

  Widget _buildEventCard(_Schedule schedule) {
    // 차단/신고로 숨겨진 일정 — 내용 대신 안내만 보여주고 상세 진입을 막는다.
    if (schedule.isHidden) return _buildHiddenCard(schedule);
    final color = schedule.color;
    String timeText = schedule.time ?? '종일';
    if (schedule.isMultiDay) {
      timeText =
          '${schedule.start.month}/${schedule.start.day} - ${schedule.end.month}/${schedule.end.day}';
    }
    return GestureDetector(
      // 공휴일은 읽기 전용 — 상세/수정 화면으로 넘어가지 않는다.
      onTap: schedule.isHoliday ? null : () => onScheduleTap(schedule.id),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 44,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    timeText,
                    style: TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w400,
                      fontSize: 11,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    schedule.title,
                    style: const TextStyle(
                      fontFamily: 'Pretendard',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.gray900,
                    ),
                  ),
                  // 지출이 있으면 카드에서 바로 보이게 — 상세까지 들어가지 않아도
                  // "이 일정에 돈이 얼마 붙어 있는지"를 알 수 있어야 한다.
                  if (schedule.hasExpense) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_outlined,
                            size: 13, color: AppColors.gray500),
                        const SizedBox(width: 4),
                        Text(
                          formatWon(schedule.expenseTotal),
                          style: const TextStyle(
                            fontFamily: 'Pretendard',
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: AppColors.ledgerInk,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            // 공휴일은 참석자 대신 '공휴일' 배지를 보여준다(수정 불가 표시).
            if (schedule.isHoliday)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '공휴일',
                  style: TextStyle(
                    fontFamily: 'Pretendard',
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: color,
                  ),
                ),
              )
            else
              _buildAvatarStack(schedule),
          ],
        ),
      ),
    );
  }

  /// 차단/신고로 숨겨진 일정 카드 — 일기/일정 상세와 같은 톤의 안내(읽기 전용).
  Widget _buildHiddenCard(_Schedule schedule) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.visibility_off_outlined,
              size: 18, color: AppColors.gray400),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hiddenReasonMessage(schedule.hiddenReason, noun: '일정'),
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

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.calendar_today_outlined,
            size: 48,
            color: AppColors.gray200,
          ),
          SizedBox(height: 12),
          Text(
            '일정이 없어요',
            style: TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w400,
              fontSize: 14,
              color: AppColors.gray400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarStack(_Schedule schedule) {
    final participants = schedule.participants.take(3).toList();
    if (participants.isEmpty) return const SizedBox.shrink();
    final palette = [
      AppColors.primary,
      AppColors.blue,
      AppColors.green,
    ];
    return SizedBox(
      width: 28 + (participants.length - 1) * 16.0,
      height: 28,
      child: Stack(
        children: List.generate(participants.length, (i) {
          final p = participants[i];
          final color = palette[i % palette.length];
          return Positioned(
            left: i * 16.0,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: p.profileImage != null && p.profileImage!.isNotEmpty
                  ? Image.network(
                      p.profileImage!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _avatarFallback(p.name, color),
                    )
                  : _avatarFallback(p.name, color),
            ),
          );
        }),
      ),
    );
  }

  Widget _avatarFallback(String name, Color color) {
    return Center(
      child: Text(
        name.isNotEmpty ? name[0] : '?',
        style: TextStyle(
          fontFamily: 'Pretendard',
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: color,
        ),
      ),
    );
  }
}
