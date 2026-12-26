import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../state/reports_state.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'new_check_screen.dart';
import 'report_screen.dart';
import 'settings_tab.dart';

void openNewCheck(BuildContext context, {bool paste = false}) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => NewCheckScreen(openPaste: paste)));
}

void openReport(BuildContext context, String id) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportScreen(reportId: id)));
}

const List<IconData> _navIcons = [Icons.home_rounded, Icons.receipt_long_rounded, Icons.tune_rounded];
const List<String> _navLabels = ['Home', 'Reports', 'Settings'];

/// Phone: bottom bar. Laptop and tablet: a side rail. The pages are the same.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ReportsState>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final pages = IndexedStack(
      index: _index,
      children: [
        HomeTab(onSeeAll: () => setState(() => _index = 1)),
        const ReportsTab(),
        const SettingsTab(),
      ],
    );
    if (width >= Breakpoints.rail) {
      return Scaffold(
        body: Row(
          children: [
            _Rail(
              index: _index,
              extended: width >= Breakpoints.extendedRail,
              onSelect: (i) => setState(() => _index = i),
            ),
            Expanded(child: Glow(child: pages)),
          ],
        ),
      );
    }
    return Scaffold(
      body: Glow(child: pages),
      bottomNavigationBar: _BottomBar(index: _index, onSelect: (i) => setState(() => _index = i)),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 6, 36, 14),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border, width: 1),
            boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 8), blurRadius: 24)],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var i = 0; i < _navLabels.length; i++)
                Semantics(
                  button: true,
                  selected: i == index,
                  label: _navLabels[i],
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == index ? Colors.white : Colors.transparent,
                      ),
                      child: Icon(_navIcons[i], color: i == index ? const Color(0xFF0B0B0C) : p.muted),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.index, required this.extended, required this.onSelect});

  final int index;
  final bool extended;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      width: extended ? 240 : 96,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.border, width: 1)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (extended)
                const BrandMark(size: 20)
              else
                Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border, width: 1),
                    ),
                    child: Icon(Icons.directions_car_filled_rounded, color: p.onAccent),
                  ),
                ),
              const SizedBox(height: 28),
              if (extended)
                ChunkyButton(label: 'New check', icon: Icons.add_rounded, expand: true, onPressed: () => openNewCheck(context))
              else
                Center(
                  child: Semantics(
                    button: true,
                    label: 'New check',
                    child: ChunkyCard(
                      color: p.accent,
                      radius: 14,
                      padding: EdgeInsets.zero,
                      onTap: () => openNewCheck(context),
                      child: SizedBox(width: 52, height: 52, child: Icon(Icons.add_rounded, color: p.onAccent)),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              for (var i = 0; i < _navLabels.length; i++) ...[
                Semantics(
                  button: true,
                  selected: i == index,
                  label: _navLabels[i],
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: EdgeInsets.symmetric(vertical: extended ? 14 : 10, horizontal: extended ? 14 : 4),
                      decoration: BoxDecoration(
                        color: i == index ? p.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: i == index ? p.border : Colors.transparent, width: 2),
                        boxShadow: i == index ? [BoxShadow(color: p.shadow, offset: const Offset(0, 6), blurRadius: 18)] : null,
                      ),
                      child: extended
                          ? Row(
                              children: [
                                Icon(_navIcons[i], color: i == index ? p.onAccent : p.text),
                                const SizedBox(width: 12),
                                Text(
                                  _navLabels[i],
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: i == index ? p.onAccent : p.text,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                Icon(_navIcons[i], color: i == index ? p.onAccent : p.text),
                                const SizedBox(height: 3),
                                Text(
                                  _navLabels[i],
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: i == index ? p.onAccent : p.text,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onSeeAll});

  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final reports = context.watch<ReportsState>();
    final p = Pal.of(context);
    final recent = reports.items.take(3).toList();

    final hello = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(auth.name.isEmpty ? 'Salam' : 'Salam, ${auth.name}', style: TextStyle(fontSize: 15, color: p.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        FadeSlide(delay: const Duration(milliseconds: 60), child: Text('Check a used car\nbefore you pay', style: displayStyle(38, p.text, spacing: -1.2, height: 1.1))),
        const SizedBox(height: 24),
        FadeSlide(
          delay: const Duration(milliseconds: 160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: () => openNewCheck(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Check a car'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => openNewCheck(context, paste: true),
                icon: const Icon(Icons.content_paste_rounded),
                label: const Text('Paste an ad'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: p.text,
                  side: BorderSide(color: p.border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FadeSlide(
          delay: const Duration(milliseconds: 280),
          child: ChunkyCard(
          glow: p.chili,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
                child: Text('Fair price, red flags\nand what to ask the seller.', style: displayStyle(20, p.text, spacing: -0.4, height: 1.22)),
              ),
              const CarPhoto(height: 200, borderRadius: BorderRadius.vertical(bottom: Radius.circular(16))),
            ],
          ),
        ),
        ),
      ],
    );

    final recentColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: SectionTitle('Recent reports', top: 0)),
            if (reports.items.length > 3)
              ChunkyButton(label: 'See all', compact: true, color: p.surface, textColor: p.text, onPressed: onSeeAll),
          ],
        ),
        const SizedBox(height: 4),
        if (reports.loading && reports.items.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (reports.error != null && reports.items.isEmpty)
          Column(
            children: [
              Text(reports.error!),
              const SizedBox(height: 8),
              ChunkyButton(label: 'Try again', compact: true, onPressed: reports.load),
            ],
          )
        else if (recent.isEmpty)
          const EmptyState(icon: Icons.receipt_long_rounded, text: 'No reports yet. Tap "New check" to start.')
        else
          for (var i = 0; i < recent.length; i++) ...[
            FadeSlide(
              delay: Duration(milliseconds: 70 * i.clamp(0, 8)),
              child: ReportTile(report: recent[i], onTap: () => openReport(context, recent[i].id)),
            ),
            const SizedBox(height: 18),
          ],
      ],
    );

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await reports.load();
          await auth.refreshUser();
        },
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final pad = hPad(context);
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(pad, 24, pad, 32),
              child: ResponsiveBody(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: hello),
                          const SizedBox(width: 36),
                          Expanded(flex: 6, child: recentColumn),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [hello, const SizedBox(height: 28), recentColumn, const SizedBox(height: 8), const DisclaimerBanner()],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ReportsTab extends StatelessWidget {
  const ReportsTab({super.key});

  Future<void> _confirmDelete(BuildContext context, String id) async {
    final reports = context.read<ReportsState>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showChunkyConfirm(
      context,
      title: 'Delete this report?',
      body: 'The report, its chat and its steps will be deleted.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (ok != true) return;
    try {
      await reports.remove(id);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = context.watch<ReportsState>();
    final p = Pal.of(context);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: reports.load,
        child: LayoutBuilder(
          builder: (context, box) {
            final pad = hPad(context);
            final content = (box.maxWidth > 1100 ? 1100.0 : box.maxWidth) - pad * 2;
            final cols = content >= 900 ? 3 : (content >= 560 ? 2 : 1);
            const gap = 18.0;
            final itemWidth = (content - gap * (cols - 1) - 6) / cols;
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(pad, 24, pad, 32),
              child: ResponsiveBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('My reports', style: displayStyle(32, p.text)),
                    const SizedBox(height: 18),
                    if (reports.loading && reports.items.isEmpty)
                      const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                    else if (reports.error != null && reports.items.isEmpty)
                      Column(
                        children: [
                          Text(reports.error!),
                          const SizedBox(height: 8),
                          ChunkyButton(label: 'Try again', compact: true, onPressed: reports.load),
                        ],
                      )
                    else if (reports.items.isEmpty)
                      const Center(child: EmptyState(icon: Icons.receipt_long_rounded, text: 'No saved reports yet.'))
                    else
                      Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (var i = 0; i < reports.items.length; i++)
                            SizedBox(
                              width: itemWidth,
                              child: FadeSlide(
                                delay: Duration(milliseconds: 70 * i.clamp(0, 8)),
                                child: ReportTile(
                                  report: reports.items[i],
                                  onTap: () => openReport(context, reports.items[i].id),
                                  onDelete: () => _confirmDelete(context, reports.items[i].id),
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
