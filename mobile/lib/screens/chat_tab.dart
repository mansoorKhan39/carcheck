import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../models/report.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

class _Msg {
  const _Msg(this.role, this.text);

  final String role;
  final String text;

  bool get mine => role == 'user';
}

const List<String> _suggestions = [
  'Is this price fair?',
  'What should I ask the seller?',
  'What should I check first?',
  'Which photos should I retake?',
];

/// FR-50 / FR-51: chat about ONE report. The server answers only from the report data.
class ChatTab extends StatefulWidget {
  const ChatTab({super.key, required this.report});

  final Report report;

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> with AutomaticKeepAliveClientMixin {
  final List<_Msg> _messages = [];
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _load() async {
    final api = context.read<ApiClient>();
    try {
      final r = await api.get('/reports/${widget.report.id}/chat');
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(asList(r['messages'], (m) => _Msg(asStr(m['role']), asStr(m['text']))));
        _loading = false;
      });
      _toBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    final api = context.read<ApiClient>();
    setState(() {
      _messages.add(_Msg('user', text));
      _sending = true;
      _error = null;
      if (preset == null) _input.clear();
    });
    _toBottom();
    try {
      final r = await api.post(
        '/reports/${widget.report.id}/chat',
        body: {'message': text},
        timeout: const Duration(seconds: 60),
      );
      if (!mounted) return;
      setState(() {
        _messages.add(_Msg('assistant', asStr(r['reply'])));
        _sending = false;
      });
      _toBottom();
    } catch (e) {
      if (!mounted) return;
      // the server saves a question only together with its answer, so we take it back too
      setState(() {
        _messages.removeLast();
        _sending = false;
        _error = friendlyError(e);
        if (preset == null) _input.text = text;
      });
    }
  }

  Widget _bubble(BuildContext context, _Msg m) {
    final p = Pal.of(context);
    final mine = m.mine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          margin: const EdgeInsets.only(bottom: 16, right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: mine ? p.accent : p.surface,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
            border: Border.all(color: p.border, width: 1),
            boxShadow: [BoxShadow(color: p.shadow, offset: const Offset(0, 6), blurRadius: 18)],
          ),
          child: SelectableText(
            m.text,
            style: TextStyle(
              fontSize: 15.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: mine ? p.onAccent : p.text,
            ),
          ),
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ask about this car', style: displayStyle(22, p.text)),
          const SizedBox(height: 6),
          Text(
            'I answer only from this report. If it is not in the report, I will say I am unsure.',
            style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final s in _suggestions) ChunkyChip(label: s, selected: false, onTap: () => _send(s)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = Pal.of(context);
    final pad = hPad(context);
    return ResponsiveBody(
      maxWidth: 800,
      child: Column(
        children: [
          Padding(padding: EdgeInsets.fromLTRB(pad, 4, pad, 8), child: const DisclaimerBanner()),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    controller: _scroll,
                    padding: EdgeInsets.symmetric(horizontal: pad, vertical: 8),
                    children: [
                      if (_messages.isEmpty) _intro(context),
                      for (final m in _messages) FadeSlide(duration: const Duration(milliseconds: 320), offset: 10, child: _bubble(context, m)),
                      if (_sending)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ChunkyCard(
                            hardShadow: false,
                            radius: 14,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: p.text),
                                ),
                                const SizedBox(width: 10),
                                const Text('Thinking...', style: TextStyle(fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          if (_error != null)
            Padding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tint(p.chili, p.surface, 40),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.chili, width: 2),
                ),
                child: Text(_error!, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(pad, 4, pad, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: fieldDecoration(context, label: 'Ask about this car').copyWith(counterText: ''),
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: ChunkyButton(label: 'Send', icon: Icons.send_rounded, busy: _sending, onPressed: _send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
