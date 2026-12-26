import 'package:flutter/painting.dart';

/// Brand colors of the login theme, shared by every screen.
abstract final class AppColors {
  static const navy = Color(0xFF1B0B3B);
  static const pink = Color(0xFFFF4DA6);
  static const violet = Color(0xFF7C4DFF);

  static const primaryGradient = LinearGradient(colors: [pink, violet]);
}
