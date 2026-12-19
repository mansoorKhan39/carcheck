import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final p = Pal.of(context);
    final who = auth.name.isNotEmpty ? auth.name : auth.email;
    final initial = who.isEmpty ? '?' : who.substring(0, 1).toUpperCase();
    final pad = hPad(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(pad, 24, pad, 32),
        child: ResponsiveBody(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Settings', style: displayStyle(32, p.text)),
              const SizedBox(height: 18),
              ChunkyCard(
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.border, width: 1),
                      ),
                      child: Text(initial, style: displayStyle(24, p.onAccent)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.email.isEmpty ? 'Your account' : auth.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Unlimited checks',
                            style: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SectionTitle('Language of seller messages'),
              ChunkyToggle<String>(
                values: const ['en', 'roman_urdu', 'roman_pashto'],
                labels: const ['English', 'Roman Urdu', 'Roman Pashto'],
                selected: auth.messageLanguage,
                onChanged: auth.setLanguage,
              ),
              const SectionTitle('About'),
              _NavRow(
                icon: Icons.info_rounded,
                label: 'About and AI disclaimer',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _AboutScreen())),
              ),
              const SizedBox(height: 14),
              _NavRow(
                icon: Icons.privacy_tip_rounded,
                label: 'Privacy and data',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _PrivacyScreen())),
              ),
              const SectionTitle('Account'),
              ChunkyButton(
                label: 'Log out',
                icon: Icons.logout_rounded,
                expand: true,
                color: p.surface,
                textColor: p.text,
                onPressed: auth.logout,
              ),
              const SizedBox(height: 14),
              ChunkyButton(
                label: 'Delete my account and data',
                icon: Icons.delete_forever_rounded,
                expand: true,
                color: p.chili,
                textColor: Colors.white,
                onPressed: () => showDialog<void>(context: context, builder: (_) => const _DeleteAccountDialog()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return ChunkyCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.butter,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border, width: 1),
            ),
            child: Icon(icon, color: p.text, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password');
      return;
    }
    final auth = context.read<AuthState>();
    final nav = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.deleteAccount(_password.text);
      nav.pop();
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
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, minWidth: 320),
        child: ChunkyCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Delete your account?', style: displayStyle(22, p.text)),
              const SizedBox(height: 8),
              const Text('This permanently deletes your account, reports, chats and feedback. It cannot be undone.'),
              const SizedBox(height: 14),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: fieldDecoration(context, label: 'Your password'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: p.chili, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ChunkyButton(
                    label: 'Cancel',
                    compact: true,
                    color: p.surface,
                    textColor: p.text,
                    onPressed: _busy ? null : () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  ChunkyButton(
                    label: 'Delete',
                    compact: true,
                    color: p.chili,
                    textColor: Colors.white,
                    busy: _busy,
                    onPressed: _delete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section {
  const _Section(this.title, this.body);

  final String title;
  final String body;
}

class _InfoScreen extends StatelessWidget {
  const _InfoScreen({required this.title, required this.sections, this.showDisclaimer = false, this.note});

  final String title;
  final List<_Section> sections;
  final bool showDisclaimer;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final pad = hPad(context);
    final n = note;
    return Scaffold(
      body: Column(
        children: [
          TopBar(title: title, onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ResponsiveBody(
              maxWidth: 720,
              child: ListView(
                padding: EdgeInsets.fromLTRB(pad, 8, pad, 40),
                children: [
                  if (showDisclaimer) ...[const DisclaimerBanner(), const SizedBox(height: 8)],
                  if (n != null)
                    ChunkyCard(color: p.peach, hardShadow: false, child: Text(n, style: const TextStyle(fontWeight: FontWeight.w700))),
                  for (final s in sections) ...[
                    SectionTitle(s.title),
                    ChunkyCard(child: Text(s.body, style: const TextStyle(fontSize: 16, height: 1.45))),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  @override
  Widget build(BuildContext context) {
    return const _InfoScreen(
      title: 'About',
      showDisclaimer: true,
      sections: [
        _Section(
          'What CarCheck PK does',
          'It checks a used-car listing before you pay: a fair price range, red flags with evidence, an inspection checklist, questions for the seller and a negotiation target.',
        ),
        _Section(
          'What it does not do',
          'It does not inspect the car. It cannot detect hidden defects. It cannot prove that the mileage was changed, it can only point out numbers that look unusual. It never says that a car is safe. Always have a mechanic or an inspection centre check the car before you pay.',
        ),
        _Section(
          'How the answers are made',
          'The price range comes from a model trained on a public dataset of used-car asking prices collected in September 2026. Asking prices are not final sale prices. The verdict and the red flags come from fixed rules. AI, when it is turned on, helps to read pasted listings, write the summary and the seller messages, and answer questions. AI can make mistakes, so check important facts yourself.',
        ),
      ],
    );
  }
}

class _PrivacyScreen extends StatelessWidget {
  const _PrivacyScreen();

  @override
  Widget build(BuildContext context) {
    return const _InfoScreen(
      title: 'Privacy and data',
      note: 'Draft: update this text so that it matches exactly what the app stores when you publish it.',
      sections: [
        _Section(
          'What we store',
          'Your email, your name (if you gave it), your password in hashed form, the car details you enter, the reports we make from them, your chat messages and your feedback.',
        ),
        _Section(
          'What we do not store',
          'Photos, videos and personal documents. These features are not available yet. The listing text you paste to fill the form is not stored by us.',
        ),
        _Section(
          'AI services',
          'When AI is turned on, the listing text you paste and the car details and results of your report are sent to an AI service provider to read the listing, write the summary and the messages, and answer your questions.',
        ),
        _Section(
          'Your control',
          'You can delete a report at any time. You can delete your whole account and all its data from Settings.',
        ),
      ],
    );
  }
}
