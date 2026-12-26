import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../models/report.dart';
import '../state/reports_state.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../util/format.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/price_reasons.dart';
import 'chat_tab.dart';
import 'photos_tab.dart';

/// Open with `report` (just created, full data) or with `reportId` (from the list: we fetch the full report).
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.report, this.reportId});

  final Report? report;
  final String? reportId;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  Report? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    _report = widget.report;
    if (_report == null) _load();
  }

  Future<void> _load() async {
    final reports = context.read<ReportsState>();
    setState(() => _error = null);
    try {
      final r = await reports.fetch(widget.reportId ?? '');
      if (!mounted) return;
      setState(() => _report = r);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    }
  }

  /// Quietly reloads the report so the summary shows new photo findings.
  Future<void> _refresh() async {
    final id = _report?.id ?? widget.reportId;
    if (id == null) return;
    try {
      final r = await context.read<ReportsState>().fetch(id);
      if (!mounted) return;
      setState(() => _report = r);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final r = _report;
    Widget body;
    if (r != null) {
      body = r.status == 'FAILED'
          ? const Center(
              child: EmptyState(
                icon: Icons.error_outline,
                text: 'This report failed. Please try again.',
              ),
            )
          : _Tabs(report: r, onRefresh: _refresh);
    } else if (_error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 12),
            ChunkyButton(label: 'Try again', compact: true, onPressed: _load),
          ],
        ),
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      body: Glow(
        child: Column(
          children: [
            TopBar(title: 'Report', onBack: () => Navigator.of(context).maybePop()),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.report, this.onRefresh});

  final Report report;
  final VoidCallback? onRefresh;

  static const List<String> _labels = ['Summary', 'Red flags', 'Checklist', 'Photos', 'Owner', 'Chat', 'How we decided'];

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final pad = hPad(context);
    return DefaultTabController(
      length: _labels.length,
      child: Column(
        children: [
          ResponsiveBody(
            maxWidth: 1000,
            child: Padding(
              padding: EdgeInsets.fromLTRB(pad, 4, pad, 8),
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                labelColor: const Color(0xFF0B0B0C),
                unselectedLabelColor: p.muted,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
                splashBorderRadius: BorderRadius.circular(30),
                padding: EdgeInsets.zero,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  for (final l in _labels)
                    Tab(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(l))),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                SummaryTab(report: report, onDescribed: onRefresh),
                FlagsTab(report: report),
                ChecklistTab(report: report),
                PhotosTab(report: report, onChanged: onRefresh),
                SellerTab(report: report),
                ChatTab(report: report),
                TraceTab(report: report),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Scrolling page with a centred, not-too-wide column. Every tab uses it.
class _Page extends StatelessWidget {
  const _Page({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pad = hPad(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 8, pad, 40),
      child: ResponsiveBody(maxWidth: 1000, child: child),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w800, color: p.muted),
    );
  }
}

class _FlagCard extends StatelessWidget {
  const _FlagCard({required this.flag, this.showEvidence = false});

  final Flag flag;
  final bool showEvidence;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final sev = severityColor(flag.severity);
    return ChunkyCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 12, color: sev),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(flag.title, style: displayStyle(16, p.text, spacing: 0)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        LabelChip('${flag.severity} severity', color: sev),
                        if (showEvidence) LabelChip('Confidence: ${flag.confidence}'),
                      ],
                    ),
                    if (showEvidence) ...[
                      const SizedBox(height: 10),
                      Text(flag.evidence, style: const TextStyle(height: 1.4, fontWeight: FontWeight.w500)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ Summary

class SummaryTab extends StatefulWidget {
  const SummaryTab({super.key, required this.report, this.onDescribed});

  final VoidCallback? onDescribed;

  final Report report;

  @override
  State<SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<SummaryTab> {
  bool _feedbackSent = false;
  final _describe = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _describe.dispose();
    super.dispose();
  }

  Future<void> _sendDescription() async {
    final text = _describe.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (text.length < 5) {
      messenger.showSnackBar(const SnackBar(content: Text('Write a little about the condition first.')));
      return;
    }
    setState(() => _sending = true);
    try {
      final before = widget.report.condition?.estimate;
      final res = await context.read<ApiClient>().post('/reports/${widget.report.id}/describe',
          body: {'text': text}, timeout: const Duration(seconds: 60));
      final after = asInt(asMap(res['condition'])['estimate']);
      widget.onDescribed?.call();
      _describe.clear();
      final String note;
      if (after == null) {
        note = 'Condition saved. No price is available for this car.';
      } else if (after == before && RegExp(r'\bdents?\b', caseSensitive: false).hasMatch(text)) {
        note = 'Saved. Price stays ${lakh(after)}: dents are not deducted, they appear as repair costs.';
      } else if (after == before) {
        note = 'Condition saved. The estimate is still ${lakh(after)}.';
      } else {
        note = 'Condition saved. New estimate: ${lakh(after)}.';
      }
      messenger.showSnackBar(SnackBar(content: Text(note)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
    if (mounted) setState(() => _sending = false);
  }

  /// Removes everything typed about the condition (photo results stay).
  Future<void> _clearDescription() async {
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await api.delete('/reports/${widget.report.id}/describe');
      widget.onDescribed?.call();
      messenger.showSnackBar(const SnackBar(content: Text('Condition updates cleared.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  /// Step 2: the buyer explains the condition in words, adds photos, or both.
  Widget _describeCard(BuildContext context, bool done) {
    final p = Pal.of(context);
    final tabs = DefaultTabController.maybeOf(context);
    final told = widget.report.findings.where((f) => f.type == 'owner_text').toList();
    return ChunkyCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(done ? 'Update the condition' : 'Get a more exact price', style: displayStyle(18, p.text, spacing: -0.3)),
          const SizedBox(height: 6),
          Text('Explain the condition of the car, add photos, or both.',
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, height: 1.4)),
          if (told.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Your updates', style: TextStyle(fontWeight: FontWeight.w800)),
            for (final note in told.last.text.split('\n'))
              Text('\u2022 $note', style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4)),
            const SizedBox(height: 4),
            Text(
              told.last.issues.isEmpty
                  ? 'No problems found in this text.'
                  : 'Problems found: ${told.last.issues.map((i) => i.label).toSet().join(', ')}',
              style: TextStyle(color: p.muted, height: 1.4),
            ),
            TextButton(onPressed: _clearDescription, child: const Text('Clear all updates')),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _describe,
            minLines: 2,
            maxLines: 5,
            maxLength: 1000,
            decoration: fieldDecoration(context, label: 'For example: bumper par dent hai, engine theek hai'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ChunkyButton(label: _sending ? 'Checking...' : 'Get estimate', compact: true, onPressed: _sending ? () {} : _sendDescription),
              ChunkyButton(label: 'Add photos', icon: Icons.add_a_photo_rounded, compact: true, color: p.surface, textColor: p.text, onPressed: () => tabs?.animateTo(3)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _feedback(bool correct) async {
    String? note;
    if (!correct) {
      final c = TextEditingController();
      final ok = await showChunkyDialog<bool>(
        context,
        builder: (ctx) {
          final p = Pal.of(ctx);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What was wrong?', style: displayStyle(22, p.text)),
              const SizedBox(height: 12),
              TextField(
                controller: c,
                maxLength: 500,
                maxLines: 3,
                decoration: fieldDecoration(ctx, label: 'Optional note'),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ChunkyButton(
                    label: 'Cancel',
                    compact: true,
                    color: p.surface,
                    textColor: p.text,
                    onPressed: () => Navigator.pop(ctx, false),
                  ),
                  const SizedBox(width: 12),
                  ChunkyButton(label: 'Send', compact: true, onPressed: () => Navigator.pop(ctx, true)),
                ],
              ),
            ],
          );
        },
      );
      final text = c.text.trim();
      c.dispose();
      if (ok != true) return;
      note = text.isEmpty ? null : text;
    }
    if (!mounted) return;
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final body = <String, dynamic>{'correct': correct};
      if (note != null) body['note'] = note;
      await api.post('/reports/${widget.report.id}/feedback', body: body);
      if (!mounted) return;
      setState(() => _feedbackSent = true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Widget _stat(BuildContext context, String label, int value) {
    final p = Pal.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Label(label),
        const SizedBox(height: 4),
        Text(lakh(value), style: displayStyle(26, p.text, spacing: 0)),
        Text(pkr(value), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
      ],
    );
  }

  /// The price range for this car's condition (from the photos), or a prompt to add photos.
  Widget _conditionCard(BuildContext context) {
    final p = Pal.of(context);
    final c = widget.report.condition;
    final tabs = DefaultTabController.maybeOf(context);
    if (c == null || (!c.hasPrice && c.repairs.isEmpty)) return const SizedBox.shrink();
    if (!c.hasPrice) return ChunkyCard(padding: const EdgeInsets.all(20), child: RepairCosts(condition: c, marketValue: widget.report.priceMid));
    final verdict = c.priceVerdict;
    final color = verdict == 'ABOVE' ? p.orange : (verdict == 'BELOW' ? p.blue : p.green);
    return ChunkyCard(
      glow: color,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Price for this car's condition", style: displayStyle(18, p.text, spacing: -0.3)),
          const SizedBox(height: 4),
          if (c.estimate != null) ...[
            CountUp(value: c.estimate!, builder: (x, v) => Text(lakh(v), style: displayStyle(42, p.text, spacing: 0))),
            Text('Estimate, not a guaranteed price', style: TextStyle(color: p.muted, fontSize: 13)),
            const SizedBox(height: 8),
          ],
          Text(c.gradeText ?? '', style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          CountUp(
            value: c.bandLow!,
            builder: (c1, lo) => CountUp(value: c.bandHigh!, builder: (c2, hi) => Text('${lakh(lo)} to ${lakh(hi)}', style: displayStyle(32, p.text, spacing: -1))),
          ),
          Text('${pkr(c.bandLow!)} to ${pkr(c.bandHigh!)}', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: tint(color, p.surface, 28), borderRadius: BorderRadius.circular(14)),
            child: Text(c.message ?? '', style: const TextStyle(fontWeight: FontWeight.w700, height: 1.35)),
          ),
          const SizedBox(height: 8),
          PriceReasons(condition: c),
          const SizedBox(height: 10),
          RepairCosts(condition: c, marketValue: widget.report.priceMid),
          const SizedBox(height: 8),
          Text('A rule of thumb from the photos, not a repair quote.', style: TextStyle(color: p.muted, fontSize: 12)),
        ],
      ),
    );
  }

  /// One status per part, from the photo findings. A part with no photo is "Not checked", never "good".
  Widget _healthCard(BuildContext context) {
    final p = Pal.of(context);
    final r = widget.report;
    const names = ['Engine', 'Tyres', 'Body', 'Interior', 'Dashboard'];
    const types = [
      ['engine', 'engine_oil', 'video_coldstart'],
      ['tyre_fl', 'tyre_fr', 'tyre_rl', 'tyre_rr'],
      ['front', 'rear', 'left', 'right', 'boot', 'underbody', 'video_walkaround'],
      ['interior', 'steering', 'rear_seats'],
      ['dashboard', 'odometer', 'video_dashboard'],
    ];

    String statusOf(List<String> ts) {
      var clear = false;
      var retake = false;
      for (final f in r.findings) {
        if (!ts.contains(f.type)) continue;
        if (f.needsRetake) {
          retake = true;
          continue;
        }
        if (f.issues.isNotEmpty) return 'ISSUE';
        clear = true;
      }
      if (clear) return 'OK';
      return retake ? 'RETAKE' : 'NONE';
    }

    Color colorOf(String s) {
      switch (s) {
        case 'ISSUE':
          return p.chili;
        case 'RETAKE':
          return p.orange;
        case 'OK':
          return p.green;
        default:
          return p.muted;
      }
    }

    String textOf(String s) {
      switch (s) {
        case 'ISSUE':
          return 'Issue seen';
        case 'RETAKE':
          return 'Retake photo';
        case 'OK':
          return 'No problem found';
        default:
          return 'Not checked';
      }
    }

    final statuses = [for (final t in types) statusOf(t)];
    final checked = statuses.where((s) => s == 'OK' || s == 'ISSUE').length;
    return ChunkyCard(
      padding: const EdgeInsets.all(20),
      onTap: () => DefaultTabController.maybeOf(context)?.animateTo(3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Vehicle health', style: displayStyle(20, p.text, spacing: -0.3))),
              Text('$checked of ${names.length} checked', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < names.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: colorOf(statuses[i]))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(names[i], style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(textOf(statuses[i]), style: TextStyle(color: colorOf(statuses[i]), fontWeight: FontWeight.w700, fontSize: 13)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Based on your photos. "No problem found" means none is visible in the photo. A mechanic must still check the part.',
            style: TextStyle(color: p.muted, fontSize: 12, height: 1.35),
          ),
        ],
      ),
    );
  }

  /// Each block of the summary slides in a little after the one before it.
  List<Widget> _stagger(List<Widget> items, {int start = 0}) => [
        for (var i = 0; i < items.length; i++) FadeSlide(delay: Duration(milliseconds: 60 * (start + i).clamp(0, 14)), child: items[i]),
      ];

  Widget _statTile(BuildContext context, String value, String label) {
    final p = Pal.of(context);
    return ChunkyCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CountUp(value: int.tryParse(value) ?? 0, duration: const Duration(milliseconds: 700), builder: (c, v) => Text('$v', style: displayStyle(26, p.text, spacing: -0.5))),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _gapNote(BuildContext context, int asking, int mid) {
    final p = Pal.of(context);
    final pct = ((asking - mid) / mid * 100).round();
    final String text;
    final Color color;
    final IconData icon;
    if (pct.abs() <= 3) {
      text = 'The asking price is about the same as the most likely price.';
      color = p.green;
      icon = Icons.check_circle_rounded;
    } else if (pct > 0) {
      text = 'The asking price is $pct% above the most likely price.';
      color = pct > 15 ? p.chili : p.orange;
      icon = Icons.trending_up_rounded;
    } else {
      text = pct < -15
          ? 'The asking price is ${-pct}% below the most likely price. Be careful: very cheap can mean a hidden problem.'
          : 'The asking price is ${-pct}% below the most likely price.';
      color = pct < -15 ? p.orange : p.green;
      icon = Icons.trending_down_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: tint(color, p.surface, 28), borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3))),
        ],
      ),
    );
  }

  Widget _nextSteps(BuildContext context) {
    final p = Pal.of(context);
    final tabs = DefaultTabController.maybeOf(context);
    void go(int i) => tabs?.animateTo(i);
    return ChunkyCard(
      color: tint(p.accent, p.surface, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Before you pay', style: displayStyle(18, p.text, spacing: 0)),
          const SizedBox(height: 4),
          Text('A report is only a start. Check the car in person.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ChunkyButton(label: 'Inspection checklist', icon: Icons.checklist_rounded, compact: true, onPressed: () => go(2)),
              ChunkyButton(label: 'Add photos', icon: Icons.add_a_photo_rounded, compact: true, color: p.surface, textColor: p.text, onPressed: () => go(3)),
              ChunkyButton(label: 'Talk to the owner', icon: Icons.record_voice_over_rounded, compact: true, color: p.surface, textColor: p.text, onPressed: () => go(4)),
              ChunkyButton(label: 'Ask a question', icon: Icons.chat_bubble_rounded, compact: true, color: p.surface, textColor: p.text, onPressed: () => go(5)),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _leftColumn(BuildContext context, VerdictStyle style) {
    final r = widget.report;
    final p = Pal.of(context);
    final low = r.priceLow;
    final mid = r.priceMid;
    final high = r.priceHigh;
    final city = r.fields.city;
    final refined = r.condition?.hasPrice ?? false;
    final fuel = r.fields.fuel;
    final sub = [
      if (city != null && city.isNotEmpty) titleCase(city),
      if (fuel != null && fuel.isNotEmpty) titleCase(fuel),
      '${groupDigits(r.fields.mileage)} km',
    ].join('  -  ');
    return [
      Text(r.title, style: displayStyle(36, p.text, spacing: -1.1, height: 1.08)),
      const SizedBox(height: 8),
      Text(sub, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(child: _statTile(context, '${r.flags.length}', 'Red flags')),
          const SizedBox(width: 10),
          Expanded(child: _statTile(context, '${r.checklist.length}', 'Checks')),
          const SizedBox(width: 10),
          Expanded(child: _statTile(context, '${r.findings.length}', 'Findings')),
        ],
      ),
      const SizedBox(height: 16),
      ChunkyCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!refined && low != null && high != null) ...[
              if (mid != null) ...[
                const _Label('Estimated market price'),
                const SizedBox(height: 4),
                Text(lakh(mid), style: displayStyle(42, p.text, spacing: 0)),
                const SizedBox(height: 14),
              ],
              const _Label('Illustrative prediction range'),
              const SizedBox(height: 4),
              Text('${lakh(low)} to ${lakh(high)}', style: displayStyle(32, p.text, spacing: 0)),
              const SizedBox(height: 8),
              Text('Asking price: ${pkr(r.fields.price)}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ] else if (mid != null) ...[
              const _Label('Market price for this car, any condition'),
              const SizedBox(height: 4),
              CountUp(value: mid, builder: (c, v) => Text(lakh(v), style: displayStyle(42, p.text, spacing: 0))),
              Text(pkr(mid), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              _gapNote(context, r.fields.price, mid),
              const SizedBox(height: 18),
              const _Label('Asking price'),
              const SizedBox(height: 2),
              Text('${lakh(r.fields.price)}  -  ${pkr(r.fields.price)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ] else ...[
              const _Label('Asking price'),
              const SizedBox(height: 4),
              Text(lakh(r.fields.price), style: displayStyle(34, p.text, spacing: 0)),
              Text(pkr(r.fields.price), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
            ],
            if (low != null && high != null) ...[
              const SizedBox(height: 18),
              PriceRangeBar(low: low, high: high, price: r.fields.price),
              const SizedBox(height: 8),
              Text('Market range: ${pkr(low)} to ${pkr(high)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'The range aims to contain about 8 in 10 listing prices, measured on past data. It is not a promise for this car. Explain the condition or add photos for a condition price.',
                style: TextStyle(color: p.muted, fontSize: 13, height: 1.35),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      // Until the condition is known, only the range is shown. A suspicious listing is always flagged.
      if (refined || r.verdict == 'SUSPICIOUS') ChunkyCard(
        glow: style.color,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(color: style.color, borderRadius: BorderRadius.circular(30)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(style.icon, size: 20, color: style.onColor),
                  const SizedBox(width: 8),
                  Text(style.label, style: displayStyle(18, style.onColor, spacing: -0.2)),
                ],
              ),
            ),
            if (style.meaning.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(style.meaning, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4)),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      _conditionCard(context),
      if (refined) const SizedBox(height: 16),
      _describeCard(context, refined),
      const SizedBox(height: 16),
      _healthCard(context),
      const SizedBox(height: 16),
      const SizedBox(height: 16),
      Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (r.confidence != null) LabelChip('Confidence: ${r.confidence}'),
          if (r.trainedOn != null)
            Text('Price data trained on ${r.trainedOn}', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
        ],
      ),
      if (r.confidence == 'LOW') ...[
        const SizedBox(height: 14),
        ChunkyCard(
          color: p.peach,
          hardShadow: false,
          child: Text(
            _lowConfidenceReason(mid),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ];
  }

  String _lowConfidenceReason(int? mid) {
    if (mid != null && mid < 750000) {
      return 'This estimate has greater uncertainty because lower-priced vehicles showed weaker calibration in testing.';
    }
    if (mid != null && mid > 10000000) {
      return 'This estimate has greater uncertainty: very expensive vehicles had larger errors, so the range is wider.';
    }
    return 'We are unsure about this price: there are few similar listings. Treat the range as a rough guide.';
  }

  List<Widget> _rightColumn(BuildContext context) {
    final r = widget.report;
    final p = Pal.of(context);
    return [
      _nextSteps(context),
      const SizedBox(height: 24),
      if (r.summary != null) ...[
        ChunkyCard(
          color: p.butter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Label('The short version'),
              const SizedBox(height: 8),
              Text(r.summary!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4)),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
      ChunkyCard(
        color: p.mint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Negotiation', style: displayStyle(18, p.text, spacing: 0)),
            const SizedBox(height: 12),
            if (r.negTarget != null || r.negWalkAway != null)
              Wrap(
                spacing: 32,
                runSpacing: 14,
                children: [
                  if (r.negTarget != null) _stat(context, 'Target price', r.negTarget!),
                  if (r.negWalkAway != null) _stat(context, 'Do not pay more than', r.negWalkAway!),
                ],
              ),
            if (r.negNote != null) ...[
              const SizedBox(height: 10),
              Text(r.negNote!, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
            if (r.negTarget == null && r.negNote == null) const Text('No target price for this report.'),
          ],
        ),
      ),
      if (r.flags.isNotEmpty) ...[
        const SectionTitle('Top red flags'),
        for (final f in r.flags.take(3)) ...[_FlagCard(flag: f), const SizedBox(height: 14)],
        Text('Open the "Red flags" tab to see the proof.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
      ],
      if (r.comparables.isNotEmpty) ...[
        const SizedBox(height: 24),
        ChunkyCard(
          color: p.sky,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Similar listings we found', style: displayStyle(18, p.text, spacing: 0)),
              const SizedBox(height: 8),
              for (final c in r.comparables)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${c.year} - ${groupDigits(c.mileage)} km - ${titleCase(c.city)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(lakh(c.price), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 24),
      ChunkyCard(
        color: p.lilac,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Was this report correct?', style: displayStyle(18, p.text, spacing: 0)),
            const SizedBox(height: 12),
            if (_feedbackSent)
              const Text('Thank you for your feedback.', style: TextStyle(fontWeight: FontWeight.w700))
            else
              Row(
                children: [
                  ChunkyButton(label: 'Yes', icon: Icons.thumb_up_rounded, compact: true, onPressed: () => _feedback(true)),
                  const SizedBox(width: 12),
                  ChunkyButton(
                    label: 'No',
                    icon: Icons.thumb_down_rounded,
                    compact: true,
                    color: p.surface,
                    textColor: p.text,
                    onPressed: () => _feedback(false),
                  ),
                ],
              ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final style = verdictStyle(widget.report.verdict);
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DisclaimerBanner(),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, box) {
              final left = _stagger(_leftColumn(context, style));
              final right = _stagger(_rightColumn(context), start: 3);
              if (box.maxWidth >= 860) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: left)),
                    const SizedBox(width: 30),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: right)),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [...left, const SizedBox(height: 24), ...right],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Red flags

class FlagsTab extends StatelessWidget {
  const FlagsTab({super.key, required this.report});

  final Report report;

  @override
  Widget build(BuildContext context) {
    if (report.flags.isEmpty) {
      return const _Page(
        child: EmptyState(
          icon: Icons.check_circle_outline,
          text: 'No red-flag rule was triggered. This does not mean the car is fine: hidden defects cannot be detected from a listing.',
        ),
      );
    }
    return _Page(
      child: Column(
        children: [
          for (final f in report.flags) ...[_FlagCard(flag: f, showEvidence: true), const SizedBox(height: 16)],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Checklist

class ChecklistTab extends StatefulWidget {
  const ChecklistTab({super.key, required this.report});

  final Report report;

  @override
  State<ChecklistTab> createState() => _ChecklistTabState();
}

class _ChecklistTabState extends State<ChecklistTab> {
  Future<void> _toggle(int index, bool value) async {
    final item = widget.report.checklist[index];
    final api = context.read<ApiClient>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => item.done = value);
    try {
      await api.patch('/reports/${widget.report.id}/checklist', body: {'index': index, 'done': value});
    } catch (e) {
      if (!mounted) return;
      setState(() => item.done = !value);
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final items = widget.report.checklist;
    if (items.isEmpty) {
      return const _Page(child: EmptyState(icon: Icons.checklist, text: 'No checklist for this report.'));
    }
    final groups = <String, List<int>>{};
    for (var i = 0; i < items.length; i++) {
      groups.putIfAbsent(items[i].group, () => <int>[]).add(i);
    }
    final done = items.where((i) => i.done).length;
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$done of ${items.length} checked', style: displayStyle(22, p.text)),
          const SizedBox(height: 12),
          Container(
            height: 20,
            decoration: BoxDecoration(
              color: p.soft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border, width: 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(widthFactor: done / items.length, child: Container(color: p.green)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text('Tick items during your visit. Your ticks are saved.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          for (final entry in groups.entries) ...[
            SectionTitle(entry.key),
            for (final i in entry.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  container: true,
                  checked: items[i].done,
                  label: items[i].item,
                  child: ChunkyCard(
                    hardShadow: false,
                    radius: 14,
                    color: items[i].done ? tint(p.green, p.surface, 40) : p.surface,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    onTap: () => _toggle(i, !items[i].done),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: items[i].done ? p.green : p.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: p.border, width: 1),
                          ),
                          child: items[i].done ? const Icon(Icons.check_rounded, size: 20, color: Colors.white) : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            items[i].item,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              decoration: items[i].done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- Owner

/// Plain English points: what to ask the owner and what to say about the price.
class SellerTab extends StatelessWidget {
  const SellerTab({super.key, required this.report});

  final Report report;

  void _copy(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
  }

  Widget _numbered(BuildContext context, List<String> items) {
    final p = Pal.of(context);
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                  child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: p.onAccent)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(items[i], style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final ask = report.ownerAsk.isNotEmpty ? report.ownerAsk : report.sellerQuestions;
    final price = report.ownerPrice;
    final all = [
      'Questions for the owner:',
      for (var i = 0; i < ask.length; i++) '${i + 1}. ${ask[i]}',
      if (price.isNotEmpty) '',
      if (price.isNotEmpty) 'About the price:',
      for (final x in price) '- $x',
    ].join('\n');
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What to say to the owner', style: displayStyle(26, p.text, spacing: -0.8)),
          const SizedBox(height: 4),
          Text('Points built from this report and your photos.', style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
          const SectionTitle('Ask the owner'),
          _numbered(context, ask),
          if (price.isNotEmpty) ...[
            const SectionTitle('About the price'),
            ChunkyCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final x in price)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('-  ', style: TextStyle(fontWeight: FontWeight.w800)),
                          Expanded(child: Text(x, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ChunkyButton(
            label: 'Copy all points',
            icon: Icons.content_copy_rounded,
            compact: true,
            onPressed: () => _copy(context, all),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- Trace

const Map<String, String> _stepNames = {
  'predict_fair_price': 'Predicted the fair price',
  'detect_anomalies': 'Checked for red flags',
  'find_comparables': 'Looked for similar listings',
  'compute_negotiation_target': 'Worked out a negotiation target',
  'generate_inspection_checklist': 'Built the inspection checklist',
  'draft_seller_message': 'Prepared the questions to ask the owner',
  'write_summary': 'Wrote the summary',
  'save_report': 'Saved the report',
};

class TraceTab extends StatefulWidget {
  const TraceTab({super.key, required this.report});

  final Report report;

  @override
  State<TraceTab> createState() => _TraceTabState();
}

class _TraceTabState extends State<TraceTab> {
  List<Map<String, dynamic>>? _steps;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiClient>();
    setState(() => _error = null);
    try {
      final r = await api.get('/reports/${widget.report.id}/trace');
      if (!mounted) return;
      setState(() => _steps = asList(r['steps'], (m) => m));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final steps = _steps;
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChunkyCard(
            color: p.sky,
            hardShadow: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('These are the steps the app ran for this report.', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text('The price, the red flags and the verdict come from a trained model and fixed rules, not from AI.'),
                const SizedBox(height: 6),
                Text(
                  widget.report.agentUsed
                      ? 'AI was used to choose the steps and to write the summary and messages.'
                      : 'AI was not used for this report. Messages and the summary come from templates.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            Column(
              children: [
                Text(_error!),
                const SizedBox(height: 10),
                ChunkyButton(label: 'Try again', compact: true, onPressed: _load),
              ],
            )
          else if (steps == null)
            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
          else if (steps.isEmpty)
            const Text('No steps were recorded.')
          else
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ChunkyCard(
                  hardShadow: false,
                  radius: 14,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.border, width: 1),
                        ),
                        child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: p.onAccent)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _stepNames[asStr(steps[i]['tool'])] ?? asStr(steps[i]['tool']),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(asStr(steps[i]['summary']), style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${asStr(steps[i]['durationMs'])} ms', style: TextStyle(fontSize: 12, color: p.muted, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
