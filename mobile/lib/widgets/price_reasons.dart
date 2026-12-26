import 'package:flutter/material.dart';

import '../data/shots.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import '../util/format.dart';
import 'damage_overlay.dart';

/// "Why this price": one sentence, then every problem that counted.
class PriceReasons extends StatelessWidget {
  const PriceReasons({super.key, required this.condition});

  final Condition condition;

  String _partName(String id) {
    if (id == 'owner_text') return 'Your description';
    for (final s in kShots) {
      if (s.id == id) return s.title;
    }
    return 'Extra photo';
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    if (condition.why == null && condition.reasons.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Why this price', style: TextStyle(fontWeight: FontWeight.w800)),
        if (condition.why != null) ...[
          const SizedBox(height: 4),
          Text(condition.why!, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
        ],
        for (final r in condition.reasons)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '\u2022 ${_partName(r.part)}: ${kIssueNames[r.label] ?? r.label.replaceAll('_', ' ')} (${r.severity.toLowerCase()})',
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, height: 1.35),
            ),
          ),
      ],
    );
  }
}

/// Repair-cost estimates, kept apart from the market value. All prices come from the server.
class RepairCosts extends StatelessWidget {
  const RepairCosts({super.key, required this.condition, this.marketValue});

  final Condition condition;
  final int? marketValue;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    if (condition.repairs.isEmpty) return const SizedBox.shrink();
    final muted = TextStyle(color: p.muted, fontWeight: FontWeight.w600, fontSize: 12, height: 1.35);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Estimated repair costs', style: TextStyle(fontWeight: FontWeight.w800)),
        for (final r in condition.repairs)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.work, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (r.min != null && r.max != null) ...[
                  Text('${pkr(r.min!)} to ${pkr(r.max!)}${r.openEnded ? ' or more' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  if (condition.repairSource != null) Text('Source: ${condition.repairSource}', style: muted),
                ] else
                  Text('Cost not available', style: muted),
              ],
            ),
          ),
        if (marketValue != null) ...[
          const SizedBox(height: 10),
          Text('Estimated market value: ${lakh(marketValue!)}', style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
        const SizedBox(height: 4),
        Text('Repair estimates are separate and have not been deducted from the market value.', style: muted),
      ],
    );
  }
}
