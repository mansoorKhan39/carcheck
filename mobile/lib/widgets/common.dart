import 'package:flutter/material.dart';

import '../models/report.dart';
import '../theme/app_theme.dart';
import '../util/format.dart';
import 'chunky.dart';

/// NFR-31: shown on the report and in chat, always.
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return ChunkyCard(
      color: p.sky,
      hardShadow: false,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_rounded, size: 20, color: p.blue),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Risk reduction, not an inspection. Hidden defects cannot be detected.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.top = 24});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: p.accent,
              shape: BoxShape.circle,
              border: Border.all(color: p.border, width: 1),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: displayStyle(18, p.text, spacing: 0))),
        ],
      ),
    );
  }
}

class LabelChip extends StatelessWidget {
  const LabelChip(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tint(color ?? p.blue, p.surface, 70),
        border: Border.all(color: p.border, width: 1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: p.text, fontWeight: FontWeight.w700)),
    );
  }
}

Color severityColor(String severity) {
  switch (severity) {
    case 'HIGH':
      return const Color(0xFFFF5A5F);
    case 'MEDIUM':
      return const Color(0xFFFFA45C);
    default:
      return const Color(0xFF8E8E96);
  }
}

class VerdictStyle {
  const VerdictStyle(this.label, this.meaning, this.color, this.onColor, this.icon);

  final String label;
  final String meaning;
  final Color color;
  final Color onColor; // readable text colour on top of `color`
  final IconData icon;
}

VerdictStyle verdictStyle(String? v) {
  switch (v) {
    case 'GOOD_DEAL':
      return const VerdictStyle('Good deal', 'Priced below the fair range.', Color(0xFF7FD0FF), Color(0xFF0B0B0C), Icons.thumb_up_alt_outlined);
    case 'FAIR':
      return const VerdictStyle('Fair', 'Priced within the fair range.', Color(0xFFE8E8EC), Color(0xFF0B0B0C), Icons.balance);
    case 'OVERPRICED':
      return const VerdictStyle('Overpriced', 'Priced above the fair range.', Color(0xFFFFA94D), Color(0xFF0B0B0C), Icons.trending_up);
    case 'SUSPICIOUS':
      return const VerdictStyle(
        'Suspicious',
        'Something looks wrong. Verify the car and the seller before going further.',
        Color(0xFFFF4D55),
        Color(0xFF0B0B0C),
        Icons.warning_amber_rounded,
      );
    default:
      return const VerdictStyle('Unknown', '', Color(0xFF8E8E96), Color(0xFF0B0B0C), Icons.help_outline);
  }
}

class VerdictBadge extends StatelessWidget {
  const VerdictBadge(this.verdict, {super.key});

  final String? verdict;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final s = verdictStyle(verdict);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: s.color,
        border: Border.all(color: p.border, width: 1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: 14, color: s.onColor),
          const SizedBox(width: 5),
          Text(s.label, style: TextStyle(fontSize: 12, color: s.onColor, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Fair range as a bar, with a pin for the asking price (green pin inside the range, red outside).
class PriceRangeBar extends StatelessWidget {
  const PriceRangeBar({super.key, required this.low, required this.high, required this.price});

  final int low;
  final int high;
  final int price;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final span = (high - low) <= 0 ? low * 0.1 : (high - low).toDouble();
    final minV = low - span * 0.6;
    final maxV = high + span * 0.6;
    final inside = price >= low && price <= high;
    final pinColor = inside ? p.green : p.chili;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            double pos(num v) => ((v - minV) / (maxV - minV)).clamp(0.0, 1.0).toDouble() * w;
            final left = pos(low);
            final right = pos(high);
            final mark = pos(price);
            final markLeft = (mark - 34).clamp(0.0, w > 68 ? w - 68 : 0.0).toDouble();
            return SizedBox(
              height: 64,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 40,
                    child: Container(
                      height: 16,
                      decoration: BoxDecoration(
                        color: p.soft,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border, width: 1),
                      ),
                    ),
                  ),
                  Positioned(
                    left: left,
                    width: right - left,
                    top: 40,
                    child: Container(
                      height: 16,
                      decoration: BoxDecoration(
                        color: p.green,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border, width: 1),
                      ),
                    ),
                  ),
                  Positioned(
                    left: markLeft,
                    top: 0,
                    child: SizedBox(
                      width: 68,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: pinColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: p.border, width: 1),
                            ),
                            child: Text('Asking', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: inside ? p.onAccent : Colors.white)),
                          ),
                          Icon(Icons.arrow_drop_down, size: 26, color: pinColor),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Low end\n${lakh(low)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            Text('High end\n${lakh(high)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700), textAlign: TextAlign.end),
          ],
        ),
      ],
    );
  }
}

/// One saved report as a card (Home and Reports tabs).
class ReportTile extends StatelessWidget {
  const ReportTile({super.key, required this.report, required this.onTap, this.onDelete});

  final Report report;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  Widget _stat(BuildContext context, IconData icon, String text) {
    final p = Pal.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: p.muted),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 13)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final failed = report.status != 'DONE';
    final f = report.fields;
    final city = f.city;
    final fuel = f.fuel;
    final sub = [
      if (city != null && city.isNotEmpty) titleCase(city),
      if (fuel != null && fuel.isNotEmpty) titleCase(fuel),
      dateLabel(report.createdAt),
    ].join('  -  ');
    return ChunkyCard(
      onTap: onTap,
      glow: failed ? p.chili : verdictStyle(report.verdict).color,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline_rounded, color: p.muted),
                ),
              RoundIconButton(icon: Icons.north_east_rounded, onTap: onTap, light: true, size: 40, label: 'Open report'),
            ],
          ),
          const SizedBox(height: 10),
          Text(report.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: displayStyle(26, p.text, spacing: -0.6, height: 1.12)),
          const SizedBox(height: 18),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (failed) const LabelChip('Failed', color: Color(0xFFFF5A5F)) else VerdictBadge(report.verdict),
              _stat(context, Icons.sell_outlined, lakh(f.price)),
              _stat(context, Icons.speed_rounded, '${groupDigits(f.mileage)} km'),
            ],
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: p.butter,
              shape: BoxShape.circle,
              border: Border.all(color: p.border, width: 1),
            ),
            child: Icon(icon, size: 34, color: p.text),
          ),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
