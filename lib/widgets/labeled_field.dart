import 'package:flutter/material.dart';

/// A form field with an icon and heading above it.
class LabeledField extends StatelessWidget {
  final IconData icon;
  final String heading;
  final Widget child;
  const LabeledField({
    super.key,
    required this.icon,
    required this.heading,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 18, color: Colors.white70),
          const SizedBox(width: 8),
          Text(
            heading,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      child,
    ],
  );
}
