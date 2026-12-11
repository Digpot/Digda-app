import 'package:flutter/material.dart';

/// 흰 바탕 위의 흰 카드 — 아주 옅은 테두리 + 부드러운 그림자로만 떠 보이게 한다.
/// 앱 바탕은 흰색이 원칙이라, 회색 바탕에 기대지 않고 카드 스스로 경계를 만든다.
BoxDecoration softCard({double radius = 22, Color color = Colors.white}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color(0xFFF0F1F4)),
    boxShadow: const [
      BoxShadow(
        color: Color(0x0F191F28),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ],
  );
}
