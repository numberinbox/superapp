import 'package:flutter/widgets.dart';

abstract final class SuiteBrand {
  static const markAsset = 'assets/suite_brand/splash_mark.png';
  static const wordmarkAsset = 'assets/suite_brand/wordmark.svg';

  // These shades keep the white label readable throughout the logo's palette.
  static const actionGradient = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [
      Color(0xFF08785B),
      Color(0xFF1C589A),
      Color(0xFF7B2D91),
      Color(0xFFA63F53),
      Color(0xFF925409),
    ],
  );
}
