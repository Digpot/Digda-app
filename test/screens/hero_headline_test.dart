import 'package:digda/screens/group/hero_headline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  HeroHeadline at(DateTime now, {bool season = true, String? title, DateTime? date}) =>
      HeroHeadline.of(
        now: now,
        groupName: '우리집',
        christmasSeason: season,
        nextEventTitle: title,
        nextEventDate: date,
      );

  test('12월 크리스마스 전엔 크리스마스 D-day', () {
    expect(at(DateTime(2026, 12, 14, 23)).headline, '크리스마스까지\nD-11');
    expect(at(DateTime(2026, 12, 24)).headline, '크리스마스까지\nD-1');
    expect(at(DateTime(2026, 12, 25)).headline, '메리\n크리스마스!');
  });

  test('크리스마스가 지나면 새해 D-day, 1월 1일엔 새해 인사', () {
    expect(at(DateTime(2026, 12, 26)).headline, '새해까지\nD-6');
    expect(at(DateTime(2026, 12, 31)).headline, '새해까지\nD-1');
    expect(at(DateTime(2027, 1, 1)).headline, '새해 복\n많이 받아요!');
  });

  test('새해 뒤엔 그룹의 다음 일정 D-day', () {
    final h = at(DateTime(2027, 1, 5), title: '제주도 가족여행', date: DateTime(2027, 1, 20));
    expect(h.kicker, '📅 우리집의 다음 일정');
    expect(h.headline, '제주도 가족…\nD-15');
    expect(at(DateTime(2027, 1, 5), title: '외식', date: DateTime(2027, 1, 6)).headline, '외식\n내일');
    expect(at(DateTime(2027, 1, 5), title: '아주아주아주긴일정이름', date: DateTime(2027, 1, 5)).headline,
        '아주아주아주…\n오늘');
  });

  test('일정이 없거나 너무 멀면 계절 인사', () {
    expect(at(DateTime(2027, 1, 5)).headline, '따뜻한 겨울\n함께 보내요');
    expect(at(DateTime(2027, 1, 5), title: 'x', date: DateTime(2027, 6, 1)).headline, '따뜻한 겨울\n함께 보내요');
    expect(at(DateTime(2027, 4, 5), season: false).headline, '오늘도\n함께해요');
  });

  test('시즌이 아니면 12월이어도 크리스마스 문구 없음', () {
    expect(at(DateTime(2026, 12, 20), season: false).headline, '오늘도\n함께해요');
  });
}
