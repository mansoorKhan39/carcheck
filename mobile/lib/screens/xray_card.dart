import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';

const Map<String, String> _labelNames = {
  'scratch': 'Scratch',
  'dent': 'Dent',
  'crack': 'Crack',
  'rust': 'Rust',
  'paint_mismatch': 'Paint mismatch (possible repaint)',
  'broken_light': 'Broken light',
  'broken_glass': 'Broken glass',
  'tyre_damage': 'Tyre damage',
  'other': 'Other damage',
};

Color _severityColor(String s) {
  switch (s) {
    case 'HIGH':
      return const Color(0xFFFF4D55);
    case 'MEDIUM':
      return const Color(0xFFFFA94D);
    default:
      return Colors.white;
  }
}

class _Det {
  _Det({required this.label, required this.severity, required this.confidence, required this.x, required this.y, required this.w, required this.h});

  final String label;
  final String severity;
  final String confidence;
  final double x;
  final double y;
  final double w;
  final double h;

  factory _Det.fromJson(Map<String, dynamic> j) {
    final box = asMap(j['box']);
    double n(dynamic v) => v is num ? v.toDouble().clamp(0.0, 1.0) : 0.0;
    return _Det(
      label: asStr(j['label']),
      severity: asStr(j['severity']),
      confidence: asStr(j['confidence']),
      x: n(box['x']),
      y: n(box['y']),
      w: n(box['w']),
      h: n(box['h']),
    );
  }
}

/// Car X-Ray: the AI marks possible damage on one photo of the outside of the car.
/// The picture stays on the phone and is only sent for analysis. Only the short summary is saved with the report.
class XrayCard extends StatefulWidget {
  const XrayCard({super.key, required this.reportId, this.onDone});

  final String reportId;
  final VoidCallback? onDone;

  @override
  State<XrayCard> createState() => _XrayCardState();
}

class _XrayCardState extends State<XrayCard> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _bytes;
  double _aspect = 1.6;
  List<_Det> _dets = [];
  Finding? _finding;
  bool _busy = false;
  String? _error;

  Future<ImageSource?> _askSource() {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = Pal.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ChunkyCard(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Icon(Icons.photo_camera_rounded, color: p.text),
                    title: const Text('Take a photo', style: TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () => Navigator.pop(ctx, ImageSource.camera),
                  ),
                  ListTile(
                    leading: Icon(Icons.photo_library_rounded, color: p.text),
                    title: const Text('Choose from gallery', style: TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _mimeOf(XFile f) {
    const allowed = {'image/jpeg', 'image/png', 'image/webp'};
    final m = f.mimeType;
    if (m != null && allowed.contains(m)) return m;
    final n = f.name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _scan() async {
    if (_busy) return;
    final source = await _askSource();
    if (source == null || !mounted) return;
    final api = context.read<ApiClient>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1280, imageQuality: 70);
      if (file == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final bytes = await file.readAsBytes();
      final image = base64Encode(bytes);
      if (image.length > 880000) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = 'This photo is too big. Please use a smaller one.';
          });
        }
        return;
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final aspect = frame.image.width / frame.image.height;
      frame.image.dispose();
      codec.dispose();

      final r = await api.post(
        '/reports/${widget.reportId}/xray',
        body: {'mime': _mimeOf(file), 'image': image},
        timeout: const Duration(seconds: 90),
      );
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _aspect = aspect;
        _dets = asList(r['detections'], _Det.fromJson);
        _finding = Finding.fromJson(asMap(r['finding']));
        _busy = false;
      });
      widget.onDone?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final f = _finding;
    return ChunkyCard(
      glow: p.chili,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.center_focus_strong_rounded, color: p.text),
              const SizedBox(width: 10),
              Text('Car X-Ray', style: displayStyle(22, p.text, spacing: -0.4)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Photograph one side of the car. The AI marks possible scratches, dents, cracks, rust and paint that does not match.',
            style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, height: 1.35),
          ),
          const SizedBox(height: 14),
          if (_bytes != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: _aspect,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(_bytes!, fit: BoxFit.fill),
                    CustomPaint(painter: _BoxPainter(_dets)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (f != null) ...[
            Text(f.text, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 10),
            for (var i = 0; i < _dets.length; i++) _detRow(i, _dets[i], p),
            if (_dets.isEmpty)
              Text('No damage was marked. Hidden damage cannot be seen in a photo.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Text(
              'Marked areas are possible damage only. Check them in person. The photo was not saved.',
              style: TextStyle(color: p.muted, fontSize: 12, height: 1.35),
            ),
            const SizedBox(height: 12),
          ],
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: p.chili, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
          ],
          ChunkyButton(
            label: _busy ? 'Scanning...' : (_bytes == null ? 'Scan a photo' : 'Scan another photo'),
            icon: Icons.document_scanner_rounded,
            compact: true,
            onPressed: _busy ? null : _scan,
          ),
        ],
      ),
    );
  }

  Widget _detRow(int i, _Det d, Pal p) {
    final c = _severityColor(d.severity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c),
            child: Text('${i + 1}', style: const TextStyle(color: Color(0xFF0B0B0C), fontWeight: FontWeight.w800, fontSize: 12)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(_labelNames[d.label] ?? 'Other damage', style: const TextStyle(fontWeight: FontWeight.w700))),
          LabelChip('${d.severity.toLowerCase()} - ${d.confidence.toLowerCase()} confidence', color: c),
        ],
      ),
    );
  }
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.dets);

  final List<_Det> dets;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < dets.length; i++) {
      final d = dets[i];
      final rect = Rect.fromLTWH(d.x * size.width, d.y * size.height, d.w * size.width, d.h * size.height);
      final c = _severityColor(d.severity);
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
  bool shouldRepaint(covariant _BoxPainter oldDelegate) => oldDelegate.dets != dets;
}
