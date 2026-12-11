import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'app_router.dart';
import 'core/ads/ad_service.dart';
import 'core/di.dart';
import 'core/maintenance_gate.dart';
import 'core/notification_router.dart';
import 'core/route_observer.dart';
import 'core/update_gate.dart';
import 'features/title/title_catalog.dart';
import 'features/title/widgets/title_earned_dialog.dart';
import 'theme/colors.dart';

class DigdaApp extends StatefulWidget {
  const DigdaApp({super.key});

  @override
  State<DigdaApp> createState() => _DigdaAppState();
}

class _DigdaAppState extends State<DigdaApp> {
  // 푸시 알림 라우팅 등 위젯 밖에서도 쓰도록 전역 Navigator 키를 공유한다.
  final _navigatorKey = appNavigatorKey;
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSub;

  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    _appLinks = AppLinks();
    _initDeepLink();
    // iOS ATT 동의 — 앱이 화면에 뜬 뒤(active) 요청해야 팝업이 정상 노출된다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await AdService.requestTrackingAuthorization();
    });
    // 종료 상태에서 알림 탭으로 시작된 경우, 스플래시(최소 1200ms 후 라우팅)가
    // 자리 잡은 다음 해당 화면으로 덮어쓴다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 1600), () {
        NotificationRouter.consumePending();
      });
    });
    Di.authSession.addListener(_onAuthChanged);
    Di.titleRepository.newlyEarned.addListener(_onNewTitle);
    if (Di.authSession.isAuthenticated) {
      _primeTitles();
    }
    // 점검 게이트는 로그인 여부와 무관하게 항상 검사한다.
    _checkGates();
  }

  /// 점검 → 강제 업데이트 순서 게이트 — 스플래시/로그인 라우팅이 자리 잡은 뒤 띄운다.
  /// 점검 중이면 어차피 스토어 이동도 무의미하므로 업데이트 게이트는 건너뛴다.
  void _checkGates() {
    Future<void>.delayed(const Duration(milliseconds: 2000), () async {
      final blocked = await MaintenanceGate.check(_navigatorKey);
      if (!blocked && Di.authSession.isAuthenticated) {
        await UpdateGate.check(_navigatorKey);
      }
    });
  }

  @override
  void dispose() {
    Di.authSession.removeListener(_onAuthChanged);
    Di.titleRepository.newlyEarned.removeListener(_onNewTitle);
    _linkSub?.cancel();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!Di.authSession.isAuthenticated) {
      // 세션 만료 → 스택 전체 제거 후 로그인 화면으로 이동
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (_) => false,
      );
    } else {
      // 로그인 직후 — 현재 보유 칭호로 기준선을 잡아 이후 획득만 축하한다.
      _primeTitles();
      _checkGates();
    }
  }

  /// 기준선 설정 — 서버 카탈로그 로드 + 최초 list() 로 기존 칭호를 축하 없이 흡수한다.
  void _primeTitles() {
    TitleCatalog.ensureLoaded().then((_) {}, onError: (_) {});
    Di.titleRepository.list().then((_) {}, onError: (_) {});
  }

  /// 새로 획득한 칭호가 생기면 축하 팝업을 순차적으로 띄운다.
  void _onNewTitle() {
    if (_celebrating) return;
    final queue = Di.titleRepository.newlyEarned.value;
    if (queue.isEmpty) return;
    final ctx = _navigatorKey.currentContext;
    if (ctx == null) return;
    _celebrating = true;
    showTitleEarnedDialog(ctx, queue.first).whenComplete(() {
      _celebrating = false;
      Di.titleRepository.popNewlyEarned(); // 다음 것이 있으면 리스너 재발화
    });
  }

  Future<void> _initDeepLink() async {
    // 앱이 종료 상태에서 딥링크로 시작된 경우
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        Future.delayed(const Duration(milliseconds: 500), () {
          _handleDeepLink(initialUri);
        });
      }
    } catch (_) {}

    // 앱이 실행 중일 때 딥링크 수신
    _linkSub = _appLinks.uriLinkStream.listen(_handleDeepLink);
  }

  void _handleDeepLink(Uri uri) {
    // digda://invite?code=A3X9K2
    if (uri.scheme == 'digda' && uri.host == 'invite') {
      final code = uri.queryParameters['code'];
      if (code != null && code.length == 6) {
        _navigatorKey.currentState?.pushNamed('/code-input', arguments: code);
      }
      return;
    }
    // 카카오톡 공유 메시지의 "디그팟에서 코드 입력하기" 버튼으로 진입:
    // kakao{네이티브앱키}://kakaolink?invite_code=A3X9K2
    if (uri.scheme.startsWith('kakao') && uri.host == 'kakaolink') {
      final code = uri.queryParameters['invite_code'];
      if (code != null && code.length == 6) {
        _navigatorKey.currentState?.pushNamed('/code-input', arguments: code);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      navigatorObservers: [appRouteObserver],
      title: '디그팟',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ko', 'KR'),
        Locale('en', 'US'),
      ],
      locale: const Locale('ko', 'KR'),
      theme: ThemeData(
        useMaterial3: false,
        fontFamily: 'Pretendard',
        primaryColor: AppColors.primary,
        colorScheme: const ColorScheme.light(
          primary: AppColors.primary,
          onPrimary: AppColors.white,
          surface: AppColors.white,
          onSurface: AppColors.gray900,
        ),
        scaffoldBackgroundColor: AppColors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: AppColors.gray900),
          titleTextStyle: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            fontSize: 17,
            color: AppColors.gray900,
          ),
        ),
        splashFactory: InkRipple.splashFactory,
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        }),
        dialogTheme: DialogThemeData(
          backgroundColor: AppColors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.white,
          surfaceTintColor: Colors.transparent,
          modalBackgroundColor: AppColors.white,
          showDragHandle: false,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.gray900,
          contentTextStyle: const TextStyle(
            fontFamily: 'Pretendard',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.white,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 0,
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontFamily: 'Pretendard', fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontFamily: 'Pretendard', fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontFamily: 'Pretendard', fontWeight: FontWeight.w600),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.gray50,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: const TextStyle(color: AppColors.gray400),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
          ),
        ),
        dividerTheme: const DividerThemeData(color: AppColors.gray100, thickness: 1, space: 1),
        popupMenuTheme: PopupMenuThemeData(
          color: AppColors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
      ),
      initialRoute: '/',
      onGenerateRoute: AppRouter.generateRoute,
    );
  }
}
