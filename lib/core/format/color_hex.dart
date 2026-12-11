/// 서버에 저장된 `#RRGGBB` 문자열을 화면용 6자리(# 없음)로 정리한다.
///
/// 크리스마스 시즌(2.5.0)에 일정 색 선택지가 겨울 베리 레드(#D63D4E)로 바뀌어,
/// 그 기간에 만든 일정이 코랄(#FF6B6B) 대신 어두운 붉은색으로 저장됐다.
/// 데이터를 건드리지 않고 읽는 쪽에서 원래 코랄로 되돌려 보여 준다.
String legacyHex(String hex) {
  final cleaned = hex.replaceAll('#', '').trim().toUpperCase();
  switch (cleaned) {
    case 'D63D4E':
      return 'FF6B6B';
    case 'B4293A':
      return 'FF4D4D';
    default:
      return cleaned;
  }
}
