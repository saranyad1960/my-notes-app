import 'package:flutter/material.dart';
import 'shimmer.dart';

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;

  /// Shown before the text.
  final IconData? icon;
  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: isLoading ? null : onPressed,
        icon: icon == null ? null : Icon(icon),
        label: Text(text),
      ),
    );
    return isLoading ? Shimmer(child: button) : button;
  }
}
