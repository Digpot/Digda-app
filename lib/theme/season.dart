import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 시즌 디자인 — 어드민 "앱 운영 설정 > 시즌 디자인" 에서 고른 값을 따른다.
///
/// 서버 `GET /app-config` 의 `seasonTheme`(대문자 코드) 와 1:1 이다.
/// 앱이 모르는 코드(새 시즌이 어드민에 먼저 생긴 경우의 구버전 앱)는 [Season.none] 으로
/// 떨어져 기본 디자인을 보여 준다 — 그래서 시즌은 몇 개든 안전하게 늘릴 수 있다.
///
/// ## 새 시즌(예: 설날) 추가하는 법
/// 1. 여기 [Season] 에 값 추가 (`lunarNewYear('LUNAR_NEW_YEAR')`)
/// 2. [SeasonPalette.of] 에 그 시즌 색 추가
/// 3. [Season.logoAsset] · [Season.logoSquareAsset] 에 그 시즌 로고 추가 (`assets/svg/`)
/// 4. 장식이 필요하면 `lib/widgets/season/` 아래에 위젯을 만들고
///    `Season.current == Season.lunarNewYear` 일 때만 그리게 한다
///    (크리스마스 장식은 `lib/widgets/winter/winter_decor.dart`)
/// 5. 서버 `SeasonTheme` enum · 어드민 선택지에 같은 코드를 추가
enum Season {
  /// 기본 디자인(코랄).
  none('NONE'),

  /// 크리스마스(겨울) — 베리 레드 + 전나무 그린, 눈·전구·산타 모자.
  christmas('CHRISTMAS');

  const Season(this.code);

  /// 서버·어드민과 주고받는 코드.
  final String code;

  /// 둥근 로고(스플래시·로그인·헤더). 기본은 코랄 활짝 모찌, 크리스마스는 그린 산타 모찌.
  String get logoAsset => switch (this) {
        Season.none => 'assets/svg/logo_basic.svg',
        Season.christmas => 'assets/svg/logo.svg',
      };

  /// 각진 로고(그룹 기본 썸네일).
  String get logoSquareAsset => switch (this) {
        Season.none => 'assets/svg/logo_square_basic.svg',
        Season.christmas => 'assets/svg/logo_square.svg',
      };

  static Season fromCode(String? code) {
    final c = code?.trim().toUpperCase();
    for (final s in values) {
      if (s.code == c) return s;
    }
    return Season.none;
  }

  /// 지금 화면에 적용된 시즌.
  static Season get current => SeasonController.current;
}

/// 시즌별 색. 화면용이다 — 일정 색처럼 **데이터로 저장되는 값에는 쓰지 않는다**.
@immutable
class SeasonPalette {
  const SeasonPalette({
    required this.primary,
    required this.primaryDark,
    required this.heroGradient,
    required this.inkCardGradient,
  });

  final Color primary;
  final Color primaryDark;
  final List<Color> heroGradient;
  final List<Color> inkCardGradient;

  static const _base = SeasonPalette(
    primary: Color(0xFFFF6B6B),
    primaryDark: Color(0xFFFF4D4D),
    heroGradient: [Color(0xFFFF9A76), Color(0xFFFF6B6B), Color(0xFFF9527F)],
    inkCardGradient: [Color(0xFF232A38), Color(0xFF141922)],
  );

  static const _christmas = SeasonPalette(
    primary: Color(0xFFD63D4E), // 베리 레드
    primaryDark: Color(0xFFB4293A),
    heroGradient: [Color(0xFFE4616A), Color(0xFFC53347), Color(0xFF85203A)],
    inkCardGradient: [Color(0xFF1F5240), Color(0xFF12352A)],
  );

  static SeasonPalette of(Season s) => switch (s) {
        Season.none => _base,
        Season.christmas => _christmas,
      };
}

/// 크리스마스 장식(눈·전구·산타 모자 등)을 그릴지.
bool get isChristmasSeason => Season.current == Season.christmas;

/// 현재 시즌을 들고 있다가 서버 값이 오면 갱신한다.
///
/// 색이 화면 곳곳에 박혀 있어 실행 중에 바꾸면 반쯤 바뀐 화면이 생긴다.
/// 그래서 **스플래시가 떠 있는 동안에만** 즉시 바꾸고, 그 뒤에 받은 값은 저장만 해서
/// 다음 실행 때 적용한다. 앱 시작 직후엔 지난번 저장값으로 바로 그린다(깜빡임 없음).
class SeasonController {
  SeasonController._();

  static const _storageKey = 'season_theme';
  static const _storage = FlutterSecureStorage();

  static Season _current = Season.none;
  static Season get current => _current;

  /// MaterialApp 테마가 시즌 변경을 따라가도록 듣는다.
  static final ValueNotifier<Season> notifier = ValueNotifier(Season.none);

  static bool _live = true;

  /// 스플래시를 벗어날 때 호출 — 이후 서버 값은 다음 실행에 적용.
  static void freeze() => _live = false;

  /// runApp 전에 지난번 시즌을 복원한다. 실패하면 기본 디자인.
  static Future<void> restore() async {
    try {
      _set(Season.fromCode(await _storage
          .read(key: _storageKey)
          .timeout(const Duration(milliseconds: 800))));
    } catch (e) {
      debugPrint('[season] 복원 실패(기본 디자인): $e');
    }
  }

  /// 서버가 내려준 시즌 코드. null(구버전 서버라 필드 없음)이면 아무것도 바꾸지 않는다.
  static void onServerValue(String? code) {
    if (code == null) return;
    final next = Season.fromCode(code);
    _storage.write(key: _storageKey, value: next.code).catchError((Object e) {
      debugPrint('[season] 저장 실패: $e');
    });
    if (_live) _set(next);
  }

  /// 미리보기·테스트용 — 저장 없이 즉시 바꾼다.
  @visibleForTesting
  static void debugSet(Season s) => _set(s);

  static void _set(Season s) {
    _current = s;
    notifier.value = s;
  }
}
