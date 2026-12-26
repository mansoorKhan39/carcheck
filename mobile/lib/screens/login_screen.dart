import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../theme/app_theme.dart';
import '../util/errors.dart';
import '../widgets/chunky.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = context.read<AuthState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await auth.register(_email.text.trim(), _password.text, _name.text);
      } else {
        await auth.login(_email.text.trim(), _password.text);
      }
      // success: the app switches to Home by itself
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  Widget _sticker(BuildContext context, String text, IconData icon, double angle) {
    final p = Pal.of(context);
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: p.text),
            const SizedBox(width: 8),
            Text(text, style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, {required bool wide}) {
    final p = Pal.of(context);
    final pad = wide ? 56.0 : 24.0;
    final panel = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(pad, wide ? 56 : 24, pad, wide ? 56 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandMark(color: p.text, size: wide ? 26 : 22),
          SizedBox(height: wide ? 28 : 6),
          CarPhoto(height: wide ? 240 : 150, borderRadius: BorderRadius.circular(16)),
          SizedBox(height: wide ? 28 : 10),
          Text('Check the car.\nThen pay.', style: displayStyle(wide ? 60 : 40, p.text, spacing: -1.4, height: 1.05)),
          const SizedBox(height: 12),
          Text(
            'Gaari lene se pehle check karo.',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: p.muted),
          ),
          SizedBox(height: wide ? 32 : 20),
          Wrap(
            spacing: 12,
            runSpacing: 14,
            children: [
              _sticker(context, 'Fair price range', Icons.sell_rounded, 0),
              _sticker(context, 'Red flags with proof', Icons.flag_rounded, 0),
              _sticker(context, 'Questions for the seller', Icons.chat_bubble_rounded, 0),
            ],
          ),
        ],
      ),
    );
    // Scroll instead of overflowing (the yellow and black stripes) on short screens.
    return wide ? Center(child: SingleChildScrollView(child: panel)) : panel;
  }

  Widget _formCard(BuildContext context) {
    final p = Pal.of(context);
    return ChunkyCard(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChunkyToggle<bool>(
              values: const [false, true],
              labels: const ['Log in', 'Sign up'],
              selected: _register,
              onChanged: (v) => setState(() {
                _register = v;
                _error = null;
              }),
            ),
            const SizedBox(height: 18),
            if (_register) ...[
              TextFormField(controller: _name, decoration: fieldDecoration(context, label: 'Name (optional)')),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: fieldDecoration(context, label: 'Email'),
              validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: fieldDecoration(
                context,
                label: 'Password',
                helper: _register ? 'At least 8 characters' : null,
              ),
              validator: (v) => (v == null || v.length < 8) ? 'At least 8 characters' : null,
              onFieldSubmitted: (_) => _busy ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: tint(p.chili, p.surface, 40),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.chili, width: 2),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, size: 20, color: p.chili),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: const TextStyle(fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            ChunkyButton(
              label: _register ? 'Create account' : 'Log in',
              expand: true,
              busy: _busy,
              onPressed: _submit,
            ),
            const SizedBox(height: 18),
            const DisclaimerBanner(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Glow(
        child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth >= 900) {
            return Row(
              children: [
                Expanded(flex: 5, child: _hero(context, wide: true)),
                Expanded(
                  flex: 4,
                  child: SafeArea(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: _formCard(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _hero(context, wide: false),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: _formCard(context),
                      ),
                    ),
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
