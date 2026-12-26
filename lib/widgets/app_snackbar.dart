import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';

/// Common snackbars: red for API failure, green for mandatory API success.
class AppSnackbar {
  AppSnackbar._();

  /// Red snackbar at the bottom.
  static void error(BuildContext context, String message) => _show(
    context,
    message,
    const Color(0xFFD32F2F),
    Icons.error_outline,
    top: false,
  );

  /// `ref.listen` callback: red snackbar when a provider fails to load.
  static void Function(AsyncValue<T>?, AsyncValue<T>) onLoadError<T>(
    BuildContext context,
  ) => (_, next) {
    if (next is AsyncError<T>) error(context, apiErrorMessage(next.error));
  };

  /// Green snackbar at the top.
  static void success(BuildContext context, String message) => _show(
    context,
    message,
    const Color(0xFF2E7D32),
    Icons.check_circle_outline,
    top: true,
  );

  static void _show(
    BuildContext context,
    String message,
    Color color,
    IconData icon, {
    required bool top,
  }) {
    // A floating SnackBar sits at the bottom; a large bottom margin lifts it
    // to the top of the screen.
    final mq = MediaQuery.of(context);
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          margin: top
              ? EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  mq.size.height - mq.padding.top - 120,
                )
              : null,
          dismissDirection: top ? DismissDirection.up : DismissDirection.down,
          content: Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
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
