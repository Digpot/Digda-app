import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../app_router.dart';
import '../theme/season.dart';
import '../core/config/env.dart';
import '../core/di.dart';
import '../theme/app_theme.dart';
import '../screens/video/video_download_dialog.dart';
import '../screens/video/video_player_screen.dart';
import '../screens/video/video_vault_screen.dart';
import '../widgets/app_dialog.dart';
import 'mock/mock_api.dart';
import 'mock/mock_data.dart';

/// 실제 화면을 서버 없이 띄우는 dev 미리보기. 응답은 mock_data.dart 의 가짜 데이터.
///   flutter build web -t lib/dev/app_preview_main.dart
///   ...index.html?route=/group-home
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) => MockApiInterceptor.note('ERR ${d.exceptionAsString().split("\n").first}');
  try {
    await Env.load();
  } catch (_) {}
  Di.bootstrap();
  Di.apiClient.debugInterceptors.insert(0, MockApiInterceptor(mockRoutes));
  Di.activeGroup.enter(groupRoomId: kMockGroupId, groupRoomName: '우리 가족 여행', isOwner: true);
  try {
    await Di.userSession.refresh();
  } catch (e) {
    MockApiInterceptor.note("ERR profile $e");
  }
  // 모찌 탭 첫 진입 온보딩·디코 컷씬은 건너뛴다(본 화면을 보려고).
  if (Uri.base.queryParameters['intro'] != '1') {
    const s = FlutterSecureStorage();
    try {
      await s.write(key: 'digda.characterIntroSeen', value: 'true');
      await s.write(key: 'digda.dikoIntroSeen.', value: 'true');
    } catch (_) {}
  }
  // 시즌: ?season=NONE|CHRISTMAS (기본 CHRISTMAS). 서버 값처럼 넣고 바로 고정한다.
  SeasonController.onServerValue(Uri.base.queryParameters['season'] ?? 'CHRISTMAS');
  SeasonController.freeze();
  final route = Uri.base.queryParameters['route'] ?? '/group-home';
  runApp(_PreviewApp(route: route));
}

class _PreviewApp extends StatelessWidget {
  const _PreviewApp({required this.route});

  final String route;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ko', 'KR')],
      locale: const Locale('ko', 'KR'),
      initialRoute: route,
      onGenerateRoute: _previewRoute,
      onGenerateInitialRoutes: (name) => [_previewRoute(RouteSettings(name: name))],
      builder: (context, child) {
        if (Uri.base.queryParameters['debug'] != '1') return child!;
        return Stack(children: [
          child!,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: ValueListenableBuilder<List<String>>(
                valueListenable: MockApiInterceptor.log,
                builder: (_, lines, __) => Container(
                  color: const Color(0xDD000000),
                  padding: const EdgeInsets.all(4),
                  child: Text(lines.take(30).join('\n'),
                      style: const TextStyle(color: Color(0xFF00FF88), fontSize: 8, decoration: TextDecoration.none)),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// 미리보기 전용 경로 — 인자가 필요한 화면이나 팝업을 바로 띄운다.
Route<dynamic> _previewRoute(RouteSettings s) {
  final arg = Uri.base.queryParameters['arg'];
  Widget? page;
  switch (s.name) {
    case '/preview/video-vault':
      page = const VideoVaultScreen();
    case '/preview/video-player':
      page = VideoPlayerScreen(
        url: '${Uri.base.origin}/sample.mp4',
        title: '트리 점등식 🎄',
        onDownload: () async {},
      );
    case '/preview/error-popup':
      page = const _PopupHost(kind: 'error');
    case '/preview/download':
      page = const _PopupHost(kind: 'download');
  }
  if (page != null) return MaterialPageRoute(settings: s, builder: (_) => page!);
  return AppRouter.generateRoute(RouteSettings(name: s.name, arguments: arg ?? s.arguments));
}

/// 빈 화면 위에 팝업을 띄워 디자인을 확인한다.
class _PopupHost extends StatefulWidget {
  const _PopupHost({required this.kind});

  final String kind;

  @override
  State<_PopupHost> createState() => _PopupHostState();
}

class _PopupHostState extends State<_PopupHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.kind == 'error') {
        showErrorPopup(
          context,
          title: '영상 용량이 너무 커요',
          message: '영상은 200MB 이하만 올릴 수 있어요.\n선택한 영상은 312.4MB 예요.',
        );
      } else {
        downloadVideoWithDialog(
          context,
          urlProvider: () => Completer<String>().future,
          fileName: 'preview.mp4',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => const VideoVaultScreen();
}
