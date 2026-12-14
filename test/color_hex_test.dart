import 'package:flutter/painting.dart';
import 'package:digda/core/format/color_hex.dart';
import 'package:digda/theme/colors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('크리스마스 시즌에 저장된 어두운 붉은색은 코랄로 읽는다', () {
    expect(legacyHex('#D63D4E'), 'FF6B6B');
    expect(legacyHex('#d63d4e'), 'FF6B6B');
    expect(legacyHex('#B4293A'), 'FF4D4D');
  });

  test('다른 색은 그대로 둔다', () {
    expect(legacyHex('#A78BFA'), 'A78BFA');
    expect(legacyHex('#FF6B6B'), 'FF6B6B');
  });

  test('일정 저장색(eventRed)은 시즌과 무관하게 코랄이다', () {
    expect(AppColors.eventRed, const Color(0xFFFF6B6B));
  });
}
