import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../screens/otp_screen.dart';
import 'app_snackbar.dart';

/// Call from build() of Login/Signup. Pushes the OTP screen when an OTP is
/// sent and shows errors. Only reacts while this route is on top, so the
/// Login screen underneath Signup doesn't also navigate.
void listenAuthFlow(BuildContext context, WidgetRef ref) {
  ref.listen<AuthState>(authProvider, (prev, next) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (prev?.status != AuthStatus.otpSent &&
        next.status == AuthStatus.otpSent) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const OtpScreen()),
      );
    }
    AppSnackbar.showAuth(context, next);
  });
}
