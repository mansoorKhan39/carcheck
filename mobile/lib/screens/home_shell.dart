import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../state/reports_state.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import 'new_check_screen.dart';
import 'report_screen.dart';
import 'settings_tab.dart';

void openNewCheck(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewCheckScreen()));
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
            Expanded(child: pages),
          ],
        ),
      );
    }
    return Scaffold(
      body: pages,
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
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Row(
            children: [
              for (var i = 0; i < _navLabels.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: _navLabels[i],
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(i),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 64,
                            height: 34,
                            decoration: BoxDecoration(
                              color: i == index ? p.accent : Colors.transparent,
                              borderRadius: BorderRadius.circular(17),
                              border: Border.all(color: i == index ? p.border : Colors.transparent, width: 2),
                            ),
                            child: Icon(_navIcons[i], color: i == index ? p.onAccent : p.text),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _navLabels[i],
                            style: TextStyle(fontSize: 12, fontWeight: i == index ? FontWeight.w800 : FontWeight.w600),
                          ),
                        ],
                      ),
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
                        borderRadius: BorderRadius.circular(14),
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
        Text(auth.name.isEmpty ? 'Salam!' : 'Salam, ${auth.name}', style: displayStyle(34, p.text, height: 1.1)),
        const SizedBox(height: 8),
        Text(
          'Paste or type a used-car listing. We check the price and the risks.',
          style: TextStyle(fontSize: 16, color: p.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 22),
        ChunkyButton(label: 'New check', icon: Icons.add_rounded, expand: true, onPressed: () => openNewCheck(context)),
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
          for (final r in recent) ...[
            ReportTile(report: r, onTap: () => openReport(context, r.id)),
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
                          for (final r in reports.items)
                            SizedBox(
                              width: itemWidth,
                              child: ReportTile(
                                report: r,
                                onTap: () => openReport(context, r.id),
                                onDelete: () => _confirmDelete(context, r.id),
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
