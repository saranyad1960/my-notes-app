import 'dart:async';
import 'package:flutter/material.dart';

/// Icon and text shown inside the app's status messages.
class MessageRow extends StatelessWidget {
  final String message;
  final IconData icon;
  const MessageRow({super.key, required this.message, required this.icon});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: Colors.white),
      const SizedBox(width: 12),
      Expanded(
        child: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    ],
  );
}

/// A message pinned below the status bar, for use in an [Overlay]. Unlike a
/// [SnackBar], the keyboard doesn't move it. Calls [onDismissed] after a few
/// seconds or when swiped up.
class TopMessage extends StatefulWidget {
  final String message;
  final IconData icon;
  final Color color;
  final VoidCallback onDismissed;

  const TopMessage({
    super.key,
    required this.message,
    required this.icon,
    required this.color,
    required this.onDismissed,
  });

  @override
  State<TopMessage> createState() => _TopMessageState();
}

class _TopMessageState extends State<TopMessage> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 4), widget.onDismissed);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Dismissible(
          key: const ValueKey('top-message'),
          direction: DismissDirection.up,
          onDismissed: (_) => widget.onDismissed(),
          child: Semantics(
            liveRegion: true,
            child: Material(
              color: widget.color,
              elevation: 6,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: MessageRow(message: widget.message, icon: widget.icon),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
