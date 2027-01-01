import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../theme/app_colors.dart';
import 'top_message.dart';

/// Common messages: red for API failure, green for mandatory API success.
class AppSnackbar {
  AppSnackbar._();

  /// The success message now on screen, if any.
  static OverlayEntry? _top;

  /// Red snackbar at the bottom, above the keyboard.
  static void error(BuildContext context, String message) {
    hide(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        content: MessageRow(message: message, icon: Icons.error_outline),
      ),
    );
  }

  /// `ref.listen` callback: red snackbar when a provider fails to load.
  static void Function(AsyncValue<T>?, AsyncValue<T>) onLoadError<T>(
    BuildContext context,
  ) => (_, next) {
    if (next is AsyncError<T>) error(context, apiErrorMessage(next.error));
  };

  /// Green message at the top. It is not a [SnackBar] because one can't stay at
  /// the top while the keyboard opens and closes.
  static void success(BuildContext context, String message) {
    hide(context);
    final entry = OverlayEntry(
      builder: (_) => TopMessage(
        message: message,
        icon: Icons.check_circle_outline,
        color: AppColors.success,
        onDismissed: _removeTop,
      ),
    );
    _top = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  /// Removes whichever message is showing.
  static void hide(BuildContext context) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    _removeTop();
  }

  static void _removeTop() {
    _top
      ?..remove()
      ..dispose();
    _top = null;
  }

  /// Shows the snackbar matching an auth state change, if any.
  static void showAuth(BuildContext context, AuthState state) {
    if (state.status == AuthStatus.failure) {
      error(context, state.error ?? 'Something went wrong');
    } else if (state.status == AuthStatus.otpSent && state.message != null) {
      final otp = state.devOtp;
      success(context, otp == null ? state.message! : 'OTP: $otp');
    }
  }
}
