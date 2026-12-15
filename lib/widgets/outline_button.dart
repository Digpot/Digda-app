import 'package:flutter/material.dart';
import '../theme/colors.dart';

class AppOutlineButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color? _borderColor;
  final Color? _textColor;
  Color get borderColor => _borderColor ?? AppColors.primary;
  Color get textColor => _textColor ?? AppColors.primary;
  final double height;

  const AppOutlineButton({
    super.key,
    required this.text,
    this.onPressed,
    Color? borderColor,
    Color? textColor,
    this.height = 52,
  }) : _borderColor = borderColor, _textColor = textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 345,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: borderColor, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Pretendard',
            fontWeight: FontWeight.w700,
            fontSize: 15,
            height: 1.21,
            letterSpacing: 0,
            color: textColor,
          ),
        ),
      ),
    );
  }
}
