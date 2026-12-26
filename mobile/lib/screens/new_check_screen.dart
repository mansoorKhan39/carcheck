import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/auth_state.dart';
import '../state/reports_state.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../util/format.dart';
import '../widgets/chunky.dart';
import 'analysing_view.dart';
import 'report_screen.dart';

const List<String> _fuels = ['petrol', 'diesel', 'hybrid', 'cng', 'lpg', 'electric'];
const List<String> _transmissions = ['manual', 'automatic'];

String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

String? Function(String?) _intIn(int min, int max, {bool required = true}) {
  return (String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return required ? 'Required' : null;
    final n = int.tryParse(t.replaceAll(',', ''));
    if (n == null) return 'Numbers only';
    if (n < min || n > max) return 'Must be between $min and $max';
    return null;
  };
}

int _toInt(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

String _chipLabel(String o) => o.length <= 3 ? o.toUpperCase() : o[0].toUpperCase() + o.substring(1);

class NewCheckScreen extends StatefulWidget {
  const NewCheckScreen({super.key, this.openPaste = false});

  final bool openPaste; // start with the "paste the ad" box open

  @override
  State<NewCheckScreen> createState() => _NewCheckScreenState();
}

class _NewCheckScreenState extends State<NewCheckScreen> {
  final _form = GlobalKey<FormState>();
  final _listing = TextEditingController();
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _mileage = TextEditingController();
  final _price = TextEditingController();
  final _city = TextEditingController();
  final _cc = TextEditingController();
  final _condition = TextEditingController(); // what the ad says about the car's condition
  String? _fuel;
  String? _transmission;
  bool _busy = false;
  bool _parsing = false;
  late bool _pasteOpen = widget.openPaste;
  String? _parseNote;

  @override
  void initState() {
    super.initState();
    _price.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_listing, _make, _model, _year, _mileage, _price, _city, _cc, _condition]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _setText(TextEditingController c, dynamic v) {
    if (v != null && v.toString().trim().isNotEmpty) c.text = v.toString();
  }

  /// Optional: paste listing text and let the AI fill the form. The user must still check every field (FR-14).
  Future<void> _autofill() async {
    final text = _listing.text.trim();
    if (text.length < 10) {
      _toast('Paste the listing text first.');
      return;
    }
    final api = context.read<ApiClient>();
    setState(() {
      _parsing = true;
      _parseNote = null;
    });
    try {
      final r = await api.post('/listings/parse', body: {'text': text}, timeout: const Duration(seconds: 60));
      if (!mounted) return;
      final f = Map<String, dynamic>.from(r['fields'] as Map);
      final missing = (r['missing'] as List? ?? []).map((e) => e.toString()).toList();
      _setText(_make, f['make']);
      _setText(_model, f['model']);
      _setText(_year, f['year']);
      _setText(_mileage, f['mileage']);
      _setText(_price, f['price']);
      _setText(_city, f['city']);
      _setText(_cc, f['engineCc']);
      _condition.text = (r['condition'] ?? '').toString();
      final fuel = (f['fuel'] ?? '').toString().toLowerCase();
      final trans = (f['transmission'] ?? '').toString().toLowerCase();
      setState(() {
        for (final o in _fuels) {
          if (fuel.contains(o)) _fuel = o;
        }
        if (trans.contains('auto')) {
          _transmission = 'automatic';
        } else if (trans.contains('man')) {
          _transmission = 'manual';
        }
        _parsing = false;
        _parseNote = missing.isEmpty
            ? 'Filled from the listing. The AI can misread, so please check every field.'
            : 'Filled from the listing. Not found: ${missing.join(', ')}. Please fill these in and check every field, the AI can misread.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _parsing = false);
      _toast(friendlyError(e));
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final body = <String, dynamic>{
      'make': _make.text.trim(),
      'model': _model.text.trim(),
      'year': int.parse(_year.text.trim()),
      'mileage': _toInt(_mileage.text),
      'price': _toInt(_price.text),
    };
    if (_city.text.trim().isNotEmpty) body['city'] = _city.text.trim();
    if (_fuel != null) body['fuel'] = _fuel;
    if (_transmission != null) body['transmission'] = _transmission;
    final cc = _toInt(_cc.text);
    if (cc > 0) body['engineCc'] = cc;

    final reports = context.read<ReportsState>();
    final auth = context.read<AuthState>();
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      var report = await reports.create(body);
      final condition = _condition.text.trim();
      if (condition.length >= 3 && mounted) {
        // the report is already saved, so a failure here must not lose it
        try {
          await context.read<ApiClient>().post('/reports/${report.id}/describe',
              body: {'text': condition}, timeout: const Duration(seconds: 60));
          report = await reports.fetch(report.id);
        } catch (e) {
          if (mounted) _toast('Report saved, but the condition was not added. Add it from the report.');
        }
      }
      await auth.refreshUser();
      if (!mounted) return;
      nav.pushReplacement(MaterialPageRoute(builder: (_) => ReportScreen(report: report)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(friendlyError(e));
    }
  }

  Widget _chips(String label, List<String> options, String? selected, ValueChanged<String?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              ChunkyChip(
                label: _chipLabel(o),
                selected: selected == o,
                onTap: () => setState(() => onChanged(selected == o ? null : o)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _pasteCard(BuildContext context) {
    final p = Pal.of(context);
    return ChunkyCard(
      color: p.butter,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _pasteOpen = !_pasteOpen),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: p.text),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Got the ad text? Paste it', style: displayStyle(17, p.text, spacing: 0)),
                        const SizedBox(height: 2),
                        Text(
                          'We fill the form for you. You still check every field.',
                          style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _pasteOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.expand_more_rounded),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: _pasteOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _listing,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 4000,
                          decoration: fieldDecoration(
                            context,
                            label: 'Listing text',
                            hint: 'Paste the text of the ad here. Links are not opened.',
                          ),
                        ),
                        const SizedBox(height: 10),
                        ChunkyButton(
                          label: _parsing ? 'Reading...' : 'Read listing',
                          icon: Icons.text_snippet_outlined,
                          compact: true,
                          busy: _parsing,
                          onPressed: _autofill,
                        ),
                        if (_parseNote != null) ...[
                          const SizedBox(height: 10),
                          Text(_parseNote!, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    if (_busy) {
      return const Scaffold(
        body: Column(
          children: [
            TopBar(title: 'Analysing'),
            Expanded(child: AnalysingView()),
          ],
        ),
      );
    }

    final priceNumber = _toInt(_price.text);
    final pad = hPad(context);
    return Scaffold(
      body: Glow(
       child: Column(
        children: [
          TopBar(title: 'New check', onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ResponsiveBody(
              maxWidth: 900,
              child: Form(
                key: _form,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(pad, 8, pad, 40),
                  children: [
                    _pasteCard(context),
                    const SizedBox(height: 22),
                    ChunkyCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('The car', style: displayStyle(20, p.text, spacing: 0)),
                          const SizedBox(height: 14),
                          FieldGrid(
                            minItemWidth: 230,
                            children: [
                              TextFormField(
                                controller: _make,
                                textCapitalization: TextCapitalization.words,
                                decoration: fieldDecoration(context, label: 'Make *', hint: 'Toyota'),
                                validator: _required,
                              ),
                              TextFormField(
                                controller: _model,
                                textCapitalization: TextCapitalization.words,
                                decoration: fieldDecoration(context, label: 'Model *', hint: 'Corolla'),
                                validator: _required,
                              ),
                              TextFormField(
                                controller: _year,
                                keyboardType: TextInputType.number,
                                decoration: fieldDecoration(context, label: 'Model year *', hint: '2018'),
                                validator: _intIn(1990, 2027),
                              ),
                              TextFormField(
                                controller: _mileage,
                                keyboardType: TextInputType.number,
                                decoration: fieldDecoration(context, label: 'Kilometres driven *', hint: '60000', helper: 'Odometer reading, not fuel average'),
                                validator: _intIn(0, 1000000),
                              ),
                              TextFormField(
                                controller: _price,
                                keyboardType: TextInputType.number,
                                decoration: fieldDecoration(
                                  context,
                                  label: 'Asking price (PKR) *',
                                  hint: '3200000',
                                  helper: priceNumber > 0 ? '= ${lakh(priceNumber)}' : 'Full number, e.g. 3200000',
                                ),
                                validator: _intIn(1, 100000000),
                              ),
                              TextFormField(
                                controller: _city,
                                textCapitalization: TextCapitalization.words,
                                decoration: fieldDecoration(context, label: 'City (registered in)', hint: 'Lahore'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    ChunkyCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('More details (optional)', style: displayStyle(20, p.text, spacing: 0)),
                          const SizedBox(height: 14),
                          _chips('Fuel', _fuels, _fuel, (v) => _fuel = v),
                          const SizedBox(height: 18),
                          _chips('Transmission', _transmissions, _transmission, (v) => _transmission = v),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _condition,
                            minLines: 2,
                            maxLines: 6,
                            maxLength: 1000,
                            decoration: fieldDecoration(context, label: 'Condition of the car', hint: 'e.g. front door dent, engine original'),
                          ),
                          const SizedBox(height: 18),
                          FieldGrid(
                            minItemWidth: 230,
                            children: [
                              TextFormField(
                                controller: _cc,
                                keyboardType: TextInputType.number,
                                decoration: fieldDecoration(context, label: 'Engine size (cc)', hint: '1300'),
                                validator: _intIn(600, 6000, required: false),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Details you leave empty show up as red flags in the report. Ask the seller for them.',
                      style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 20),
                    ChunkyButton(label: 'Check this car', icon: Icons.search_rounded, expand: true, onPressed: _submit),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
