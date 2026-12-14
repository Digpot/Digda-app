import 'package:flutter/widgets.dart';

/// 한글 본문을 **어절(띄어쓰기) 단위로** 줄바꿈되게 만든다 — CSS `word-break: keep-all`.
///
/// Flutter 는 한글을 글자 단위로 줄바꿈해서 "있었|다" 처럼 단어 중간이 다음 줄로
/// 넘어간다. 읽는 사람에겐 엔터를 친 것처럼 보여 "줄바꿈 안 했는데 줄이 바뀌었다"는
/// 제보가 있었다. 단어 안의 글자 사이에 WORD JOINER(U+2060, 폭 0)를 넣어 단어
/// 안에서는 끊기지 않게 한다. 한 줄보다 긴 단어(URL 등)는 엔진이 알아서 자른다.
///
/// **화면 표시 전용** — 저장·전송·편집하는 문자열에는 쓰지 않는다.
String keepAllWords(String text) {
  if (text.isEmpty) return text;
  final out = StringBuffer();
  String? prev;
  for (final ch in text.characters) {
    if (prev != null && !_isSpace(prev) && !_isSpace(ch)) out.write('⁠');
    out.write(ch);
    prev = ch;
  }
  return out.toString();
}

bool _isSpace(String ch) => ch.trim().isEmpty;
