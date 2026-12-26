import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Animated gradient background with soft glowing orbs. Fully offline.
class AuthBackground extends StatefulWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  State<AuthBackground> createState() => _AuthBackgroundState();
}

class _AuthBackgroundState extends State<AuthBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _orb(
    Size size,
    double t,
    double phase,
    Alignment base,
    double d,
    Color color,
  ) {
    final dx = math.sin(t * 2 * math.pi + phase) * 0.12;
    final dy = math.cos(t * 2 * math.pi + phase) * 0.12;
    return Align(
      alignment: Alignment(base.x + dx, base.y + dy),
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy, Color(0xFF2E1A6E), Color(0xFF0E6E7E)],
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _c,
          builder: (_, _) => ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
            child: Stack(
              children: [
                _orb(
                  size,
                  _c.value,
                  0,
                  const Alignment(-0.8, -0.7),
                  size.shortestSide * 0.7,
                  AppColors.pink,
                ),
                _orb(
                  size,
                  _c.value,
                  2,
                  const Alignment(0.9, -0.2),
                  size.shortestSide * 0.6,
                  AppColors.violet,
                ),
                _orb(
                  size,
                  _c.value,
                  4,
                  const Alignment(-0.3, 0.9),
                  size.shortestSide * 0.7,
                  const Color(0xFF00E5C3),
                ),
              ],
            ),
          ),
        ),
        SafeArea(child: widget.child),
      ],
    );
  }
}
