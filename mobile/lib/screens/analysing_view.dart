import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/chunky.dart';

/// Shown while the server works on the report. A car drives, and real buying tips rotate.
class AnalysingView extends StatefulWidget {
  const AnalysingView({super.key});

  @override
  State<AnalysingView> createState() => _AnalysingViewState();
}

class _AnalysingViewState extends State<AnalysingView> with SingleTickerProviderStateMixin {
  static const List<String> _tips = [
    'See the car in daylight. Paint differences and panel gaps hide in the dark.',
    'Match the chassis and engine numbers with the papers.',
    'Never pay an advance before you see the car and the papers.',
    'Ask for a cold start. A warm engine can hide problems.',
    'Rust likes door bottoms, the boot floor and wheel arches. Look there.',
    'Get a mechanic or an inspection centre to check the car before you pay.',
  ];

  late final AnimationController _drive =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);
  Timer? _timer;
  int _tip = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) setState(() => _tip = (_tip + 1) % _tips.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _drive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 96,
                child: LayoutBuilder(
                  builder: (context, box) => AnimatedBuilder(
                    animation: _drive,
                    builder: (context, _) {
                      final t = Curves.easeInOut.transform(_drive.value);
                      return Stack(
                        children: [
                          Positioned(left: 0, right: 0, bottom: 14, child: RoadStripe(color: p.muted)),
                          Positioned(
                            left: (box.maxWidth - 68) * t,
                            bottom: 26,
                            child: Container(
                              width: 68,
                              height: 56,
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.border, width: 1),
                                boxShadow: [BoxShadow(color: p.shadow, offset: const Offset(0, 6), blurRadius: 18)],
                              ),
                              child: Icon(Icons.directions_car_filled_rounded, size: 34, color: p.onAccent),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Analysing your car...', textAlign: TextAlign.center, style: displayStyle(26, p.text)),
              const SizedBox(height: 8),
              Text(
                'This can take up to 30 seconds. Please keep the app open.',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 28),
              ChunkyCard(
                color: p.sky,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('WHILE YOU WAIT', style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w800, color: p.blue)),
                    const SizedBox(height: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        _tips[_tip],
                        key: ValueKey<int>(_tip),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
