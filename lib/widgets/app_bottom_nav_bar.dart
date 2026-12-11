import 'package:flutter/material.dart';
import '../core/di.dart';
import '../theme/colors.dart';
import 'app_dialog.dart';
import 'winter/winter_decor.dart';

class AppBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    this.onTap,
  });

  /// 이용 제한 계정은 메인 탭(홈/일정/일기/모찌)으로 이동할 수 없다 — 마이페이지만 허용.
  /// 막힌 경우 안내 팝업을 띄우고 true 를 반환한다.
  bool _blockedByRestriction(BuildContext context) {
    if (Di.userSession.profile?.restricted == true) {
      showRestrictionDialog(context);
      return true;
    }
    return false;
  }

  void _navigate(BuildContext context, int index) {
    if (currentIndex == index) return;
    const routes = ['/group-home', '/schedule', '/diary', '/character'];
    if (index < routes.length) {
      Navigator.of(context).pushReplacementNamed(routes[index]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bar = Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 66,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildTab(context, 0, '홈', Icons.home_rounded, Icons.home_outlined),
                _buildTab(context, 1, '일정', Icons.calendar_month_rounded, Icons.calendar_month_outlined),
                _buildTab(context, 2, '일기', Icons.menu_book_rounded, Icons.menu_book_outlined),
                _buildTab(context, 3, '모찌', Icons.favorite_rounded, Icons.favorite_outline_rounded),
              ],
            ),
          ),
          SizedBox(height: bottomPadding),
        ],
      ),
    );
    // 겨울 시즌 — 바 윗면에 눈밭이 깔린다. 레이아웃 높이는 바꾸지 않는다.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        bar,
        const Positioned(
          left: 0,
          right: 0,
          top: -22,
          child: SnowGround(),
        ),
      ],
    );
  }

  Widget _buildTab(BuildContext context, int index, String label, IconData activeIcon, IconData inactiveIcon) {
    final bool isSelected = currentIndex == index;
    final Color color = isSelected ? AppColors.primary : AppColors.gray400;
    final IconData icon = isSelected ? activeIcon : inactiveIcon;
    return GestureDetector(
      onTap: () {
        if (currentIndex != index && _blockedByRestriction(context)) return;
        if (onTap != null) {
          onTap!.call(index);
        } else {
          _navigate(context, index);
        }
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary.withValues(alpha: 0.1) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 24, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Pretendard',
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
