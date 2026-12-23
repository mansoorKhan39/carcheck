import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Fades a widget in while it slides up a little. Give each item in a list a longer [delay] so they appear one after another.
class FadeSlide extends StatefulWidget {
  const FadeSlide({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 18,
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget child;
  final Duration delay;
  final double offset;
  final Duration duration;

  @override
  State<FadeSlide> createState() => _FadeSlideState();
}

class _FadeSlideState extends State<FadeSlide> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(offset: Offset(0, (1 - _a.value) * widget.offset), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Counts a number up from zero to [value] (for prices and counters).
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.builder, this.duration = const Duration(milliseconds: 1000)});

  final num value;
  final Widget Function(BuildContext context, int value) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => builder(context, v.round()),
    );
  }
}

/// A gentle up-and-down float that never stops (for the car on the login screen).
class Floaty extends StatefulWidget {
  const Floaty({super.key, required this.child, this.amplitude = 8, this.period = const Duration(milliseconds: 3200)});

  final Widget child;
  final double amplitude;
  final Duration period;

  @override
  State<Floaty> createState() => _FloatyState();
}

class _FloatyState extends State<Floaty> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period)..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, (Curves.easeInOut.transform(_c.value) - 0.5) * widget.amplitude * 2),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// The car picture. Uses assets/images/car_photo.jpg; if that file is missing, the drawn car is shown instead.
/// It zooms out slowly when it first appears and has a soft dark fade at the bottom.
class CarPhoto extends StatelessWidget {
  const CarPhoto({super.key, this.height = 210, this.borderRadius = BorderRadius.zero});

  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final photo = Image.asset(
      'assets/images/car_photo.jpg',
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      alignment: const Alignment(-0.2, 0.1),
      errorBuilder: (context, error, stack) => Container(
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(14),
        child: Image.asset('assets/images/car.png', fit: BoxFit.contain, errorBuilder: (c, e, s) => Icon(Icons.directions_car_rounded, size: 64, color: p.muted)),
      ),
    );
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1.14, end: 1.0),
              duration: const Duration(milliseconds: 1800),
              curve: Curves.easeOutCubic,
              builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
              child: photo,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x00000000), Color(0x66000000)],
                  stops: [0.0, 0.6, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
