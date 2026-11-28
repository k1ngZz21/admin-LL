import 'package:flutter/material.dart';

import '../data/admin_store.dart';
import '../glassy/glassy.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.store});

  final AdminStore store;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.store.signIn(_email.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _loading;
    // Read here, not in initState: the screen can keep its state across a
    // quick shell -> login switch. An attempt's own message takes priority.
    final error = _error ?? widget.store.signOutReason;
    final narrow = MediaQuery.sizeOf(context).width < 480;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(GlassTokens.space4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: GlassPanel(
                opacity: 0.12,
                padding: EdgeInsets.fromLTRB(
                  narrow ? 20 : 36,
                  28,
                  narrow ? 20 : 36,
                  narrow ? 24 : 32,
                ),
                child: AutofillGroup(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const WovenBand(),
                        const SizedBox(height: 28),
                        const Center(child: BrandMark(size: 64)),
                        const SizedBox(height: 18),
                        Semantics(
                          header: true,
                          child: Text(
                            'LearnLite Admin',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Sign in with your LearnLite administrator account',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: GlassTokens.textMuted),
                        ),
                        const SizedBox(height: 28),
                        GlassTextField(
                          controller: _email,
                          label: 'Email',
                          icon: Icons.alternate_email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email, AutofillHints.username],
                          onSubmitted: (_) => _passwordFocus.requestFocus(),
                          validator: (v) =>
                              _emailPattern.hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email',
                        ),
                        const SizedBox(height: 14),
                        GlassTextField(
                          controller: _password,
                          focusNode: _passwordFocus,
                          label: 'Password',
                          icon: Icons.lock_outline,
                          obscure: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 16),
                          _Notice(
                            icon: Icons.error_outline_rounded,
                            color: GlassTokens.danger,
                            text: error,
                          ),
                        ],
                        const SizedBox(height: 20),
                        GlassButton(
                          label: _loading ? 'Signing in…' : 'Sign in',
                          icon: _loading ? null : Icons.login_rounded,
                          expand: true,
                          onPressed: busy ? null : _submit,
                        ),
                        if (_loading) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(minHeight: 2),
                        ],
                        const SizedBox(height: 18),
                        const Text(
                          'UI demo: any email and password signs in.\n'
                          'All data is sample data kept in memory.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: GlassTokens.textMuted,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(GlassTokens.radiusSm),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4))),
          ],
        ),
      ),
    );
  }
}
