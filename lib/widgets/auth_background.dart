import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Background shared by every screen. Follows the light or dark theme, and
/// keeps the status bar icons readable on screens without an app bar.
class AuthBackground extends StatelessWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconBrightness = theme.brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: iconBrightness,
        // iOS describes the bar itself, not its icons.
        statusBarBrightness: theme.brightness,
      ),
      child: ColoredBox(
        color: theme.colorScheme.surface,
        child: SizedBox.expand(child: SafeArea(child: child)),
      ),
    );
  }
}
