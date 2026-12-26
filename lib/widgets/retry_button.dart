import 'package:flutter/material.dart';

/// Shown in place of content that failed to load.
class RetryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const RetryButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(foregroundColor: Colors.white),
    child: Text(label),
  );
}
