import 'package:digda/core/text/keep_all.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _lines(String shown, double width) {
  final p = TextPainter(
    text: TextSpan(text: shown, style: const TextStyle(fontSize: 16)),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
  final out = <String>[];
  var start = 0;
  for (final m in p.computeLineMetrics()) {
    final end = p.getPositionForOffset(Offset(width, m.baseline - 2)).offset;
    out.add(shown.substring(start, end).replaceAll('⁠', '').trim());
    start = end;
  }
  return out;
}

void main() {
  const text = '오늘 아침에 일어나 보니 창밖이 온통 하얗게 변해 있었다. 손은 꽁꽁 얼었지만 마음은 따뜻했던 하루!';
  final words = text.split(' ').toSet();

  test('단어 중간에서 줄이 끊기지 않는다', () {
    for (final w in [180.0, 230.0, 300.0]) {
      for (final line in _lines(keepAllWords(text), w)) {
        for (final piece in line.split(' ')) {
          expect(words.contains(piece), isTrue, reason: 'width=$w line="$line"');
        }
      }
    }
  });

  test('원래 줄바꿈·이모지·빈 문자열은 그대로', () {
    expect(keepAllWords('가나\n다라').replaceAll('⁠', ''), '가나\n다라');
    expect(keepAllWords('👨‍👩‍👧 가족').replaceAll('⁠', ''), '👨‍👩‍👧 가족');
    expect(keepAllWords(''), '');
  });

  test('한 줄보다 긴 단어도 화면 밖으로 넘치지 않는다', () {
    final lines = _lines(keepAllWords('https://example.com/아주아주아주아주아주아주긴주소'), 120);
    expect(lines.length, greaterThan(1));
  });
}
