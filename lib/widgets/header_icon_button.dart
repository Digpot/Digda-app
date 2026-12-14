import 'package:flutter/material.dart';

import '../theme/colors.dart';

/// 화면 상단 헤더의 아이콘 버튼. 아이콘은 작아도 누르는 영역은 44pt 로 넉넉히 잡는다
/// (iOS HIG 최소 터치 영역). 탭하면 옅은 원형 반응이 난다.
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.color = AppColors.gray800,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      type: MaterialType.transparency,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          width: 40,
          height: 44,
          child: Icon(icon, size: 24, color: color),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
