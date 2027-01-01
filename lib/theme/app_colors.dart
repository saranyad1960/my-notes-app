import 'package:flutter/painting.dart';

/// Status colors that stay the same in light and dark mode. Every other color
/// comes from the theme's `ColorScheme`.
abstract final class AppColors {
  static const error = Color(0xFFD32F2F);
  static const success = Color(0xFF2E7D32);
}
