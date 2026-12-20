import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// One problem the AI marked on a photo. The box is given as fractions (0 to 1) of the photo.
class DamageMark {
  const DamageMark({required this.label, required this.severity, required this.confidence, this.x, this.y, this.w, this.h});

  final String label;
  final String severity;
  final String confidence;
  final double? x;
  final double? y;
  final double? w;
  final double? h;

  bool get hasBox => x != null && y != null && w != null && h != null;
}

const Map<String, String> kIssueNames = {
  'scratch': 'Scratch',
  'dent': 'Dent',
  'crack': 'Crack',
  'rust': 'Rust',
  'paint_mismatch': 'Paint does not match (possible repaint)',
  'broken_light': 'Broken light',
  'broken_glass': 'Broken glass',
  'tyre_wear': 'Worn tyre',
  'tyre_damage': 'Damaged tyre',
  'oil_leak': 'Possible oil or fluid leak',
  'corrosion': 'Corrosion',
  'worn_interior': 'Worn interior',
  'warning_light': 'Warning light',
  'odometer_mismatch': 'Odometer does not match the listing',
  'other': 'Something unusual',
};

Color severityColor(String s) {
  switch (s) {
    case 'HIGH':
      return const Color(0xFFFF4D55);
    case 'MEDIUM':
      return const Color(0xFFFFA94D);
    default:
      return Colors.white;
  }
}

/// A photo with numbered boxes drawn over the marked problems.
class DamageOverlay extends StatelessWidget {
  const DamageOverlay({super.key, required this.bytes, required this.aspect, required this.marks});

  final Uint8List bytes;
  final double aspect;
  final List<DamageMark> marks;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: aspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(bytes, fit: BoxFit.fill),
            CustomPaint(painter: _BoxPainter(marks)),
          ],
        ),
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.marks);

  final List<DamageMark> marks;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < marks.length; i++) {
      final m = marks[i];
      if (!m.hasBox) continue;
      final rect = Rect.fromLTWH(m.x! * size.width, m.y! * size.height, m.w! * size.width, m.h! * size.height);
      final c = severityColor(m.severity);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = c,
      );
      final number = TextPainter(
        text: TextSpan(text: '${i + 1}', style: const TextStyle(color: Color(0xFF0B0B0C), fontWeight: FontWeight.w800, fontSize: 12)),
        textDirection: TextDirection.ltr,
      )..layout();
      final top = rect.top >= 20 ? rect.top - 20 : rect.top;
      final badge = Rect.fromLTWH(rect.left, top, number.width + 12, 20);
      canvas.drawRRect(RRect.fromRectAndRadius(badge, const Radius.circular(10)), Paint()..color = c);
      number.paint(canvas, Offset(badge.left + 6, badge.top + math.max(0, (20 - number.height) / 2)));
    }
  }

  @override
  bool shouldRepaint(covariant _BoxPainter oldDelegate) => oldDelegate.marks != marks;
}
