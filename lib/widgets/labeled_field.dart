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
          Icon(
            icon,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Text(heading, style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
      const SizedBox(height: 8),
      child,
    ],
  );
}
