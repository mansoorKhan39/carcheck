import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../api/api_client.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import 'xray_card.dart';

class _Slot {
  const _Slot(this.type, this.title, this.hint, this.icon, {this.video = false});

  final bool video;
  final String type; // must match the server's photo / video types
  final String title;
  final String hint;
  final IconData icon;
}

const List<_Slot> _slots = [
  _Slot('exterior', 'Outside of the car', 'Stand back so the whole car fits. Front, side or back.', Icons.directions_car_filled_rounded),
  _Slot('engine', 'Engine bay', 'Open the bonnet and show the whole engine area.', Icons.settings_rounded),
  _Slot('tyres', 'Tyres', 'Close-up of one tyre: tread and side wall.', Icons.trip_origin_rounded),
  _Slot('interior', 'Seats and steering', 'Driver seat, steering wheel and pedals.', Icons.event_seat_rounded),
  _Slot('dashboard', 'Dashboard', 'Switch the ignition on so warning lights show.', Icons.speed_rounded),
  _Slot('plate', 'Chassis / engine plate', 'Only the metal number plate. No papers.', Icons.tag_rounded),
];

const List<_Slot> _videoSlots = [
  _Slot('video_walkaround', 'Walk-around video', 'Walk slowly around the car, 20-30 seconds. Show all four sides.', Icons.videocam_rounded, video: true),
  _Slot('video_cold_start', 'Cold start video', 'Open the bonnet, start the engine from cold. Film the engine and the exhaust.', Icons.videocam_rounded, video: true),
  _Slot('video_dashboard', 'Dashboard video', 'Switch the ignition on and film the dashboard and odometer.', Icons.videocam_rounded, video: true),
];

class _TooBig implements Exception {
  const _TooBig();
}

class _BadVideo implements Exception {
  const _BadVideo();
}

/// FR-40..46: guided photos. Each photo is sent, analysed and thrown away; only the short finding is kept.
class PhotosTab extends StatefulWidget {
  const PhotosTab({super.key, required this.report, this.onChanged});

  final Report report;
  final VoidCallback? onChanged; // lets the report screen reload, so the summary shows the new findings

  @override
  State<PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<PhotosTab> with AutomaticKeepAliveClientMixin {
  final ImagePicker _picker = ImagePicker();
  late final Map<String, Finding> _done = {for (final f in widget.report.findings) f.type: f};
  final Map<String, String> _errors = {};
  String? _busy;

  @override
  bool get wantKeepAlive => true;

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
                    leading: Icon(Icons.photo_camera_rounded, color: p.accent),
                    title: const Text('Take a photo', style: TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () => Navigator.pop(ctx, ImageSource.camera),
                  ),
                  ListTile(
                    leading: Icon(Icons.photo_library_rounded, color: p.accent),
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

  Future<void> _pick(_Slot slot) async {
    if (_busy != null) return;
    if (slot.video) return _pickVideo(slot);
    final source = await _askSource();
    if (source == null || !mounted) return;
    final api = context.read<ApiClient>();
    setState(() {
      _busy = slot.type;
      _errors.remove(slot.type);
    });
    try {
      // the picker shrinks the photo, so it uploads fast on mobile data
      final file = await _picker.pickImage(source: source, maxWidth: 1280, imageQuality: 70);
      if (file == null) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      final image = base64Encode(await file.readAsBytes());
      if (image.length > 880000) throw const _TooBig();
      final r = await api.post(
        '/reports/${widget.report.id}/photos',
        body: {'type': slot.type, 'mime': _mimeOf(file), 'image': image},
        timeout: const Duration(seconds: 60),
      );
      if (!mounted) return;
      setState(() {
        _done[slot.type] = Finding.fromJson(asMap(r['finding']));
        _busy = null;
      });
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _errors[slot.type] = e is _TooBig ? 'This photo is too big. Please use a smaller one.' : friendlyError(e);
      });
    }
  }

  /// Records or picks a short clip, takes a few key frames on the phone and sends only those frames.
  Future<void> _pickVideo(_Slot slot) async {
    if (kIsWeb) {
      setState(() => _errors[slot.type] = 'Video check works in the phone app (APK). In Chrome, please use photos.');
      return;
    }
    final source = await _askSource();
    if (source == null || !mounted) return;
    final api = context.read<ApiClient>();
    setState(() {
      _busy = slot.type;
      _errors.remove(slot.type);
    });
    try {
      final file = await _picker.pickVideo(source: source, maxDuration: const Duration(seconds: 30));
      if (file == null) {
        if (mounted) setState(() => _busy = null);
        return;
      }
      final frames = <Map<String, String>>[];
      for (final ms in const [1000, 5000, 10000, 16000]) {
        final bytes = await VideoThumbnail.thumbnailData(
          video: file.path,
          imageFormat: ImageFormat.JPEG,
          maxWidth: 960,
          quality: 60,
          timeMs: ms,
        );
        if (bytes == null || bytes.isEmpty) continue;
        final image = base64Encode(bytes);
        if (image.length > 440000) continue;
        // a clip shorter than the time asked for repeats its last frame, so skip identical frames
        if (frames.isNotEmpty && frames.last['image'] == image) continue;
        frames.add({'mime': 'image/jpeg', 'image': image});
      }
      if (frames.length < 2) throw const _BadVideo();
      final r = await api.post(
        '/reports/${widget.report.id}/video',
        body: {'type': slot.type, 'frames': frames},
        timeout: const Duration(seconds: 90),
      );
      if (!mounted) return;
      setState(() {
        _done[slot.type] = Finding.fromJson(asMap(r['finding']));
        _busy = null;
      });
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _errors[slot.type] = e is _BadVideo ? 'We could not read that video. Please record 15 to 30 seconds and try again.' : friendlyError(e);
      });
    }
  }

  Color _confidenceColor(String c, Pal p) {
    switch (c) {
      case 'HIGH':
        return p.green;
      case 'MEDIUM':
        return p.orange;
      default:
        return p.muted;
    }
  }

  Widget _slotCard(_Slot s, Pal p) {
    final f = _done[s.type];
    final err = _errors[s.type];
    final busy = _busy == s.type;
    return ChunkyCard(
      onTap: _busy == null ? () => _pick(s) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint(p.accent, p.surface, 40),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(s.icon, color: p.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title, style: displayStyle(16, p.text, spacing: 0)),
                    const SizedBox(height: 2),
                    Text(s.hint, style: TextStyle(color: p.muted, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (busy)
                const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              else if (f != null)
                LabelChip('${f.confidence} confidence', color: _confidenceColor(f.confidence, p))
              else
                Icon(s.video ? Icons.video_call_rounded : Icons.add_a_photo_rounded, color: p.muted),
            ],
          ),
          if (busy)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(s.video ? 'Looking at your video...' : 'Looking at your photo...', style: TextStyle(color: p.muted)),
            ),
          if (f != null && !busy) ...[
            const SizedBox(height: 12),
            Text(f.text),
            const SizedBox(height: 6),
            Text(s.video ? 'Tap to record again. The video itself was not saved.' : 'Tap to retake. The photo itself was not saved.', style: TextStyle(color: p.muted, fontSize: 12)),
          ],
          if (err != null && !busy) ...[
            const SizedBox(height: 10),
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
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 8, pad, 40),
      child: ResponsiveBody(
        maxWidth: 1000,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            XrayCard(reportId: widget.report.id, onDone: widget.onChanged),
            const SizedBox(height: 22),
            Text('${_slots.where((x) => _done.containsKey(x.type)).length} of ${_slots.length} photos checked', style: displayStyle(22, p.text)),
            const SizedBox(height: 4),
            Text(
              'Take these at the car. Each photo gets a short finding with a confidence level.',
              style: TextStyle(color: p.muted),
            ),
            const SizedBox(height: 14),
            ChunkyCard(
              color: tint(p.green, p.surface, 40),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_rounded, color: p.green),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Never photograph or film papers, ID cards or people. Photos and videos are analysed and then discarded: only the text result is saved.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final s in _slots) ...[_slotCard(s, p), const SizedBox(height: 12)],
            const SizedBox(height: 8),
            Text('Short videos', style: displayStyle(22, p.text)),
            const SizedBox(height: 4),
            Text(
              'Up to 30 seconds. We look at a few frames from the clip. Sound is not analysed yet.',
              style: TextStyle(color: p.muted),
            ),
            const SizedBox(height: 14),
            for (final s in _videoSlots) ...[_slotCard(s, p), const SizedBox(height: 12)],
            const SizedBox(height: 4),
            const DisclaimerBanner(),
          ],
        ),
      ),
    );
  }
}
