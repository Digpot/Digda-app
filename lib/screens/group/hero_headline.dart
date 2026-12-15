/// 홈 히어로 카드의 작은 라벨(kicker)과 큰 문구(headline).
///
/// 크리스마스가 지나도 "D-day" 가 멈추지 않도록 그때그때 **다음 날짜**를 센다.
///  - 크리스마스 시즌: 12/1~24 크리스마스 D-n → 12/25 메리 크리스마스 →
///    12/26~31 새해 D-n → 1/1 새해 인사 → 그 뒤엔 그룹의 다음 일정 D-n
///  - 시즌이 아니면: 그룹의 다음 일정 D-n, 없으면 기본 인사
/// 다음 일정도 없으면 계절 인사로 끝난다.
class HeroHeadline {
  const HeroHeadline(this.kicker, this.headline);

  final String kicker;
  final String headline;

  /// 다음 일정은 이 기간 안이어야 히어로에 띄운다(너무 먼 일정은 의미가 없다).
  static const nextEventWindowDays = 60;

  static HeroHeadline of({
    required DateTime now,
    required String groupName,
    required bool christmasSeason,
    String? nextEventTitle,
    DateTime? nextEventDate,
  }) {
    final today = DateTime(now.year, now.month, now.day);

    if (christmasSeason && now.month == 12) {
      if (now.day <= 24) {
        final left = DateTime(now.year, 12, 25).difference(today).inDays;
        return HeroHeadline('🎄 $groupName의 크리스마스', '크리스마스까지\nD-$left');
      }
      if (now.day == 25) {
        return HeroHeadline('🎄 $groupName의 크리스마스', '메리\n크리스마스!');
      }
      final left = DateTime(now.year + 1, 1, 1).difference(today).inDays;
      return HeroHeadline('🎉 $groupName의 새해', '새해까지\nD-$left');
    }
    if (christmasSeason && now.month == 1 && now.day == 1) {
      return HeroHeadline('🎉 $groupName의 새해', '새해 복\n많이 받아요!');
    }

    if (nextEventTitle != null && nextEventDate != null) {
      final d = DateTime(nextEventDate.year, nextEventDate.month, nextEventDate.day);
      final diff = d.difference(today).inDays;
      if (diff >= 0 && diff <= nextEventWindowDays) {
        final when = diff == 0 ? '오늘' : (diff == 1 ? '내일' : 'D-$diff');
        return HeroHeadline('📅 $groupName의 다음 일정', '${_short(nextEventTitle)}\n$when');
      }
    }

    return christmasSeason
        ? HeroHeadline('❄️ $groupName', '따뜻한 겨울\n함께 보내요')
        : HeroHeadline(groupName, '오늘도\n함께해요');
  }

  /// 큰 글씨 한 줄에 들어가게 자른다.
  static String _short(String title) {
    final t = title.trim();
    final chars = t.runes.toList();
    return chars.length <= 7
        ? t
        : '${String.fromCharCodes(chars.take(6)).trimRight()}…';
  }
}
