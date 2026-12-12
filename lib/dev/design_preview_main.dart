import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/app_dialog.dart';
import '../widgets/back_header.dart';
import '../widgets/feature_card.dart';
import '../widgets/group_list_tile.dart';
import '../widgets/primary_button.dart';
import '../widgets/winter/winter_decor.dart';

/// 디자인 개편 확인용 — 서버/로그인 없이 공용 위젯을 모아 띄운다.
///   flutter run -d chrome -t lib/dev/design_preview_main.dart
void main() => runApp(const _App());

class _App extends StatelessWidget {
  const _App();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: false,
        fontFamily: 'Pretendard',
        colorScheme: const ColorScheme.light(primary: AppColors.primary),
        scaffoldBackgroundColor: AppColors.white,
      ),
      home: const _Home(),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            const BackHeader(title: '우리 영상 보관함'),
            const SizedBox(height: 8),
            GroupListTile(name: '우리 가족 여행', memberCount: '4명', onTap: () {}),
            const SizedBox(height: 12),
            FeatureCard(
              icon: Icons.calendar_month_rounded,
              iconBgColor: const Color(0xFFFFE9EC),
              iconColor: AppColors.primary,
              cardBgColor: AppColors.gray50,
              title: '일정 공유하기',
              subtitle: '함께 가는 날을 한눈에',
              onTap: () {},
            ),
            const SizedBox(height: 12),
            FeatureCard(
              icon: Icons.menu_book_rounded,
              iconBgColor: const Color(0xFFE3F7EE),
              iconColor: AppColors.green,
              cardBgColor: AppColors.gray50,
              title: '그림일기',
              subtitle: '오늘의 순간을 남겨요',
              onTap: () {},
            ),
            const SizedBox(height: 20),
            PrimaryButton(text: '영상 올리기', onPressed: () {}),
            const SizedBox(height: 12),
            Builder(
              builder: (ctx) => PrimaryButton(
                text: '오류 팝업 보기',
                backgroundColor: AppColors.gray900,
                onPressed: () => showErrorPopup(
                  ctx,
                  title: '영상 용량이 너무 커요',
                  message: '영상은 200MB 이하만 올릴 수 있어요.\n선택한 영상은 312.4MB 예요.',
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: SantaHatOn(
        child: FloatingActionButton(
          onPressed: () {},
          backgroundColor: AppColors.primary,
          shape: const CircleBorder(),
          child: const Icon(Icons.add, color: AppColors.white, size: 28),
        ),
      ),
      bottomNavigationBar: const AppBottomNavBar(currentIndex: 1),
    );
  }
}
