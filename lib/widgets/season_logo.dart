import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/season.dart';

/// 시즌에 맞는 디그팟 로고. 기본은 코랄 활짝 모찌, 크리스마스는 그린 산타 모찌.
///
/// 스플래시 중에 서버 시즌이 도착하면 바로 바뀌어야 하므로 [SeasonController.notifier] 를 듣는다.
/// [square] 가 true 면 각진 정사각 로고(그룹 기본 썸네일용).
class SeasonLogo extends StatelessWidget {
  const SeasonLogo({
    super.key,
    this.width,
    this.height,
    this.square = false,
    this.fit = BoxFit.contain,
  });

  final double? width;
  final double? height;
  final bool square;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Season>(
      valueListenable: SeasonController.notifier,
      builder: (context, season, _) => SvgPicture.asset(
        square ? season.logoSquareAsset : season.logoAsset,
        width: width,
        height: height,
        fit: fit,
      ),
    );
  }
}
