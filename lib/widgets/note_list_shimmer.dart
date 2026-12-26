import 'package:flutter/material.dart';
import 'shimmer_box.dart';

/// Placeholder cards shown while a list of notes loads.
class NoteListShimmer extends StatelessWidget {
  const NoteListShimmer({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: List.generate(
      3,
      (_) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: ShimmerBox(width: double.infinity, height: 72),
      ),
    ),
  );
}
