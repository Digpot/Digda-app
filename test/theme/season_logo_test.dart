import 'dart:io';

import 'package:digda/theme/season.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('기본 시즌은 코랄 로고, 크리스마스는 그린 산타 로고', () {
    expect(Season.none.logoAsset, 'assets/svg/logo_basic.svg');
    expect(Season.none.logoSquareAsset, 'assets/svg/logo_square_basic.svg');
    expect(Season.christmas.logoAsset, 'assets/svg/logo.svg');
    expect(Season.christmas.logoSquareAsset, 'assets/svg/logo_square.svg');
  });

  test('모든 시즌의 로고 파일이 실제로 있다', () {
    for (final s in Season.values) {
      expect(File(s.logoAsset).existsSync(), isTrue, reason: s.logoAsset);
      expect(File(s.logoSquareAsset).existsSync(), isTrue, reason: s.logoSquareAsset);
    }
  });

  test('기본 로고는 코랄 배경, 크리스마스 로고는 그린 배경', () {
    expect(File(Season.none.logoAsset).readAsStringSync(), contains('#FF6B6B'));
    expect(File(Season.christmas.logoAsset).readAsStringSync(), contains('#1F5C46'));
  });
}
