import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../api/api_client.dart';
import '../data/shots.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../util/format.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import '../widgets/damage_overlay.dart';
import '../widgets/motion.dart';
import '../widgets/price_reasons.dart';

/// The last upload for one shot, kept on the phone so the AI's boxes can be drawn on the photo.
class _Fresh {
  _Fresh({required this.bytes, required this.aspect, required this.marks, required this.finding});

  final Uint8List bytes;
  final double aspect;
  final List<DamageMark> marks;
  final Finding finding;
}

/// Guided photo check. The buyer takes the photos on the list. For every photo the AI says if it is the right,
/// clear photo (or how to take it again) and what problems it can see. Photos are never stored.
class PhotosTab extends StatefulWidget {
  const PhotosTab({super.key, required this.report, this.onChanged});

  final Report report;
  final VoidCallback? onChanged; // lets the report screen reload, so the summary shows the new results

  @override
  State<PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<PhotosTab> with AutomaticKeepAliveClientMixin {
  final ImagePicker _picker = ImagePicker();
  late final Map<String, Finding> _done = {for (final f in widget.report.findings) f.type: f};
  final Map<String, _Fresh> _fresh = {};
  final Map<String, String> _errors = {};
  late Condition? _condition = widget.report.condition;
  String? _busy;
  bool _pricing = false;
  late int? _seenEstimate = widget.report.condition?.estimate; // what the buyer saw last

  @override
  bool get wantKeepAlive => true;

  int get _count => _done.length;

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

  bool _isVideo(String id) => kShots.any((s) => s.id == id && s.video);

  /// Records or picks a short clip, takes a few key frames on the phone and sends only those frames. The video stays on the phone.
  Future<void> _pickVideo(String shotId, String? title) async {
    if (kIsWeb) {
      setState(() => _errors[shotId] = 'Videos work in the phone app (APK). In Chrome, please use photos.');
      return;
    }
    final source = await _askSource();
    if (source == null || !mounted) return;
    final api = context.read<ApiClient>();
    setState(() {
      _busy = shotId;
      _errors.remove(shotId);
    });
    try {
      final file = await _picker.pickVideo(source: source, maxDuration: const Duration(seconds: 30));
      if (file == null) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      final frames = <Map<String, String>>[];
      Uint8List? first;
      for (final ms in const [1000, 5000, 10000, 16000]) {
        final bytes = await VideoThumbnail.thumbnailData(video: file.path, imageFormat: ImageFormat.JPEG, maxWidth: 960, quality: 60, timeMs: ms);
        if (bytes == null || bytes.isEmpty) continue;
        final image = base64Encode(bytes);
        if (image.length > 440000) continue;
        // a clip shorter than the time asked for repeats its last frame, so skip identical frames
        if (frames.isNotEmpty && frames.last['image'] == image) continue;
        first ??= bytes;
        frames.add({'mime': 'image/jpeg', 'image': image});
      }
      if (frames.length < 2 || first == null) {
        if (mounted) {
          setState(() {
            _busy = null;
            _errors[shotId] = 'We could not read that video. Please record 15 to 30 seconds and try again.';
          });
        }
        return;
      }
      final codec = await ui.instantiateImageCodec(first);
      final frame = await codec.getNextFrame();
      final aspect = frame.image.width / frame.image.height;
      frame.image.dispose();
      codec.dispose();
      final r = await api.post(
        '/reports/${widget.report.id}/inspect',
        body: {'shot': shotId, 'frames': frames},
        timeout: const Duration(seconds: 120),
      );
      if (!mounted) return;
      _applyResult(r, first, aspect, title ?? 'Video');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _errors[shotId] = friendlyError(e);
      });
    }
  }

  /// [shotId] is one of the guided shots, or "extra" for any other photo.
  Future<void> _pick(String shotId, {String? title}) async {
    if (_busy != null) return;
    final replacing = shotId != 'extra' && _done.containsKey(shotId);
    if (!replacing && _count >= kMaxPhotos) {
      setState(() => _errors[shotId] = 'You can add up to $kMaxPhotos photos to one report.');
      return;
    }
    if (_isVideo(shotId)) return _pickVideo(shotId, title);
    final source = await _askSource();
    if (source == null || !mounted) return;
    final api = context.read<ApiClient>();
    setState(() {
      _busy = shotId;
      _errors.remove(shotId);
    });
    try {
      // the picker shrinks the photo, so it uploads fast on mobile data
      final file = await _picker.pickImage(source: source, maxWidth: 1280, imageQuality: 70);
      if (file == null) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      final bytes = await file.readAsBytes();
      final image = base64Encode(bytes);
      if (image.length > 880000) {
        if (mounted) {
          setState(() {
            _busy = null;
            _errors[shotId] = 'This photo is too big. Please use a smaller one.';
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
        '/reports/${widget.report.id}/inspect',
        body: {'shot': shotId, 'mime': _mimeOf(file), 'image': image},
        timeout: const Duration(seconds: 90),
      );
      if (!mounted) return;
      _applyResult(r, bytes, aspect, title ?? 'Photo');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _errors[shotId] = friendlyError(e);
      });
    }
  }

  /// Reads the server's answer for one photo or video, updates the list and shows the result sheet.
  void _applyResult(Map<String, dynamic> r, Uint8List bytes, double aspect, String title) {
    final res = asMap(r['result']);
    final id = asStr(res['id']);
    final marks = <DamageMark>[];
    final issues = <FindingIssue>[];
    final rawIssues = res['issues'];
    for (final raw in (rawIssues is List ? rawIssues : const [])) {
      final m = asMap(raw);
      final box = asMap(m['box']);
      double? n(dynamic v) => v is num ? v.toDouble().clamp(0.0, 1.0) : null;
      marks.add(DamageMark(
        label: asStr(m['label']),
        severity: asStr(m['severity']),
        confidence: asStr(m['confidence']),
        x: n(box['x']),
        y: n(box['y']),
        w: n(box['w']),
        h: n(box['h']),
      ));
      issues.add(FindingIssue(asStr(m['label']), asStr(m['severity'])));
    }
    final finding = Finding(
      type: id,
      text: asStr(res['message']),
      confidence: nz(res['confidence']) ?? 'LOW',
      status: nz(res['status']) ?? 'UNCLEAR',
      quality: nz(res['quality']) ?? 'GOOD',
      issues: issues,
      odometerKm: asInt(res['odometerKm']),
    );
    setState(() {
      _done[id] = finding;
      _fresh[id] = _Fresh(bytes: bytes, aspect: aspect, marks: marks, finding: finding);
      if (r['condition'] is Map) _condition = Condition.fromJson(asMap(r['condition']));
      _busy = null;
    });
    widget.onChanged?.call();
    if (mounted) _showResult(id, title);
  }

  void _showResult(String id, String title) {
    final fresh = _fresh[id];
    if (fresh == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = Pal.of(ctx);
        final f = fresh.finding;
        final retake = f.needsRetake;
        final headline = retake ? 'Please take this photo again' : (f.issues.isEmpty ? 'This photo is clear' : 'Possible problems found');
        final color = retake ? p.orange : (f.issues.isEmpty ? p.green : p.chili);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ChunkyCard(
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(headline, style: displayStyle(22, color, spacing: -0.4)),
                    const SizedBox(height: 12),
                    DamageOverlay(bytes: fresh.bytes, aspect: fresh.aspect, marks: fresh.marks),
                    const SizedBox(height: 12),
                    Text(f.text, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
                    if (!retake && f.issues.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      for (var i = 0; i < f.issues.length; i++) _issueRow(i, f.issues[i]),
                    ],
                    if (f.odometerKm != null) ...[
                      const SizedBox(height: 8),
                      Text('Odometer read by the AI: ${groupDigits(f.odometerKm!)} km', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
                    ],
                    const SizedBox(height: 10),
                    Text('The AI can only see what is in the photo or the video frames. Nothing was saved except the result.', style: TextStyle(color: p.muted, fontSize: 12)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (retake) ...[
                          Expanded(
                            child: ChunkyButton(
                              label: 'Take it again',
                              icon: Icons.refresh_rounded,
                              compact: true,
                              onPressed: () {
                                Navigator.pop(ctx);
                                _pick(id.startsWith('extra_') ? 'extra' : id, title: title);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: ChunkyButton(
                            label: retake ? 'Later' : 'Done',
                            compact: true,
                            color: p.surface,
                            textColor: p.text,
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The "Get new estimate" button: recalculates from the saved photos and shows the price with its reasons.
  Future<void> _newEstimate() async {
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _pricing = true);
    try {
      final r = await api.post('/reports/${widget.report.id}/reprice', timeout: const Duration(seconds: 60));
      if (!mounted) return;
      final c = Condition.fromJson(asMap(r['condition']));
      final before = _seenEstimate;
      setState(() {
        _condition = c;
        _seenEstimate = c.estimate;
        _pricing = false;
      });
      widget.onChanged?.call();
      _showEstimate(c, before);
    } catch (e) {
      if (!mounted) return;
      setState(() => _pricing = false);
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  void _showEstimate(Condition c, int? before) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = Pal.of(ctx);
        final now = c.estimate;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ChunkyCard(
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('New estimate', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    if (now != null) ...[
                      Text(lakh(now), style: displayStyle(36, p.text, spacing: 0)),
                      if (before != null && before != now) Text('Before: ${lakh(before)}', style: TextStyle(color: p.muted)),
                    ] else
                      Text(c.message ?? 'Add more clear photos to get an estimate.', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    PriceReasons(condition: c),
                    const SizedBox(height: 10),
                    RepairCosts(condition: c, marketValue: widget.report.priceMid),
                    const SizedBox(height: 14),
                    ChunkyButton(label: 'Done', compact: true, onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _issueRow(int i, FindingIssue issue) {
    final c = damageColor(issue.severity);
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
          Expanded(child: Text(kIssueNames[issue.label] ?? 'Something unusual', style: const TextStyle(fontWeight: FontWeight.w700))),
          LabelChip(issue.severity.toLowerCase(), color: c),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- cards

  Widget _conditionCard(Pal p) {
    final c = _condition;
    if (c == null || !c.hasPrice) {
      return ChunkyCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Price for this car's condition", style: displayStyle(18, p.text, spacing: -0.3)),
            const SizedBox(height: 6),
            Text(
              c?.message ?? "Take the photos below. When enough of them are clear, you will see a price range for this car's condition here.",
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, height: 1.4),
            ),
            if (c != null) ...[
              const SizedBox(height: 10),
              RepairCosts(condition: c, marketValue: widget.report.priceMid),
            ],
          ],
        ),
      );
    }
    return ChunkyCard(
      glow: c.priceVerdict == 'ABOVE' ? p.orange : p.green,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Price for this car's condition", style: displayStyle(18, p.text, spacing: -0.3)),
          const SizedBox(height: 4),
          Text(c.gradeText ?? '', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          CountUp(
            value: c.bandLow!,
            builder: (c1, lo) => CountUp(value: c.bandHigh!, builder: (c2, hi) => Text('${lakh(lo)} to ${lakh(hi)}', style: displayStyle(30, p.text, spacing: -0.8))),
          ),
          Text('${pkr(c.bandLow!)} to ${pkr(c.bandHigh!)}', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Text(c.message ?? '', style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
          const SizedBox(height: 10),
          PriceReasons(condition: c),
          const SizedBox(height: 10),
          RepairCosts(condition: c, marketValue: widget.report.priceMid),
          const SizedBox(height: 8),
          Text('A rule of thumb from your photos, not a repair quote. More clear photos make it more reliable.', style: TextStyle(color: p.muted, fontSize: 12, height: 1.35)),
        ],
      ),
    );
  }

  Widget _stateIcon(Finding? f, Pal p) {
    if (f == null) return Icon(Icons.photo_camera_outlined, color: p.muted);
    if (f.needsRetake) return Icon(Icons.refresh_rounded, color: p.orange);
    if (f.issues.isNotEmpty) return Icon(Icons.error_outline_rounded, color: p.chili);
    return Icon(Icons.check_circle_rounded, color: p.green);
  }

  Widget _statusChip(Finding? f, Pal p) {
    if (f == null) return LabelChip('Not taken', color: p.muted);
    if (f.needsRetake) return LabelChip('Retake', color: p.orange);
    if (f.issues.isNotEmpty) return LabelChip('${f.issues.length} problem${f.issues.length > 1 ? 's' : ''}', color: p.chili);
    return LabelChip('No problem found', color: p.green);
  }

  Widget _shotCard(String id, String title, String guide, Pal p, {bool tappable = true}) {
    final f = _done[id];
    final busy = _busy == id;
    final err = _errors[id];
    final retake = f != null && f.needsRetake;
    return ChunkyCard(
      onTap: tappable && _busy == null ? () => _pick(id, title: title) : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (busy) const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)) else _stateIcon(f, p),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: displayStyle(16, p.text, spacing: -0.2))),
              _statusChip(f, p),
            ],
          ),
          const SizedBox(height: 8),
          if (f == null)
            Text(guide, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, fontSize: 13, height: 1.35))
          else
            Text(f.text, style: TextStyle(color: retake ? p.orange : p.text, fontWeight: FontWeight.w600, fontSize: 13, height: 1.35)),
          if (f != null && !retake && f.issues.isEmpty) ...[
            const SizedBox(height: 8),
            Text('No problem found in this photo of the ${title.toLowerCase()}.', style: TextStyle(color: p.green, fontWeight: FontWeight.w800, fontSize: 13)),
          ],
          if (busy) ...[
            const SizedBox(height: 8),
            Text('Checking your photo...', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          ],
          if (err != null && !busy) ...[
            const SizedBox(height: 8),
            Text(err, style: TextStyle(color: p.chili, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = Pal.of(context);
    final pad = hPad(context);
    final sections = <String>[];
    for (final s in kShots) {
      if (!sections.contains(s.section)) sections.add(s.section);
    }
    final extras = _done.keys.where((k) => k.startsWith('extra_')).toList();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 8, pad, 40),
      child: ResponsiveBody(
        maxWidth: 1000,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Photo check', style: displayStyle(26, p.text, spacing: -0.8)),
            const SizedBox(height: 4),
            Text('$_count of $kMaxPhotos photos and videos. For each one the AI tells you if it is clear, or how to take it again.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            ChunkyCard(
              color: tint(p.green, p.surface, 26),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_rounded, color: p.green),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Photograph or film only the car. Never papers, ID cards or people. Photos and videos are checked and then discarded: only the result is saved.'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _conditionCard(p),
            if (_count > 0) ...[
              const SizedBox(height: 10),
              ChunkyButton(
                label: _pricing ? 'Calculating...' : 'Get new estimate',
                icon: Icons.refresh_rounded,
                compact: true,
                onPressed: (_busy != null || _pricing) ? null : _newEstimate,
              ),
            ],
            for (final section in sections) ...[
              SectionTitle(section),
              for (final s in kShots.where((x) => x.section == section)) ...[
                FadeSlide(delay: Duration(milliseconds: 40 * (kShots.indexOf(s)).clamp(0, 12)), offset: 12, child: _shotCard(s.id, s.title, s.guide, p)),
                const SizedBox(height: 12),
              ],
            ],
            SectionTitle('Extra photos (${extras.length})'),
            for (final id in extras) ...[
              _shotCard(id, 'Extra photo', '', p, tappable: false),
              const SizedBox(height: 12),
            ],
            if (_errors['extra'] != null) ...[
              Text(_errors['extra']!, style: TextStyle(color: p.chili, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
            ],
            ChunkyButton(
              label: _busy == 'extra' ? 'Checking...' : 'Add another photo',
              icon: Icons.add_a_photo_rounded,
              compact: true,
              color: p.surface,
              textColor: p.text,
              onPressed: (_busy != null || _count >= kMaxPhotos) ? null : () => _pick('extra', title: 'Extra photo'),
            ),
            const SizedBox(height: 18),
            const DisclaimerBanner(),
          ],
        ),
      ),
    );
  }
}
