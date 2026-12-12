import 'package:flutter/material.dart';
import '../theme/colors.dart';
import 'winter/winter_decor.dart';

class BackHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  /// 어두운 배경 화면용 — 화살표/타이틀을 흰색으로 그린다.
  final bool dark;

  const BackHeader({
    super.key,
    required this.title,
    this.onBack,
    this.actions,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = dark ? Colors.white : AppColors.gray900;
    return Padding(
      padding: const EdgeInsets.only(
        left: 16,
        right: 20,
        top: 6,
        bottom: 6,
      ),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onBack ?? () => Navigator.of(context).pop(),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: color),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Pretendard',
              fontWeight: FontWeight.w700,
              fontSize: 22,
              height: 1.21,
              letterSpacing: -0.4,
              color: color,
            ),
          ),
          const TitleSnowflake(),
          const Spacer(),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}
