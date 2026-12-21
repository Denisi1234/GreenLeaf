import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../service/pos_local_store.dart';
import '../core/square_core.dart';

export 'square_welcome_screen.dart';

/// Aza POS brand logo rendered cleanly inside Square POS Mobile UI geometry.
class SquareLogoMark extends StatelessWidget {
  const SquareLogoMark({
    super.key,
    this.size = 44,
    this.framed = false,
  });

  final double size;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/images/app_logo.png',
      width: framed ? size * 0.72 : size,
      height: framed ? size * 0.72 : size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(
        SqIcons.store,
        size: size * 0.65,
        color: SqColors.primary,
      ),
    );

    if (!framed) return logo;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: SqColors.canvas,
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(color: SqColors.border),
      ),
      alignment: Alignment.center,
      child: logo,
    );
  }
}

/// Pure Square Monochrome Sign-In screen.
class SquareLoginScreen extends StatefulWidget {
  const SquareLoginScreen({
    super.key,
    required this.onCreateAccount,
    required this.onForgotPassword,
    this.onBackToWelcome,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback onForgotPassword;
  final VoidCallback? onBackToWelcome;

  @override
  State<SquareLoginScreen> createState() => _SquareLoginScreenState();
}

class _SquareLoginScreenState extends State<SquareLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    final store = context.read<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final ok = await store.login(
      _identifierCtrl.text.trim(),
      _passwordCtrl.text,
    );

    if (!mounted) return;
    setState(() => _busy = false);

    if (ok) {
      if (!store.hasCompletedOnboarding) {
        await store.markOnboardingComplete();
      }
      if (!mounted) return;
      showSqToast(
        context,
        strings.isSwahili ? 'Umeingia kwa mafanikio.' : 'Signed in.',
      );
      return;
    }

    final msg = store.lastAuthError == 'user_not_found'
        ? (strings.isSwahili
            ? 'Hakuna akaunti yenye jina hili la mtumiaji au namba ya simu.'
            : 'No account found with this username or phone number.')
        : (strings.isSwahili
            ? 'Jina la mtumiaji, namba ya simu au nenosiri si sahihi.'
            : 'Invalid username, phone number, or password.');
    setState(() => _error = msg);
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            SqSpace.xl,
            SqSpace.xl,
            SqSpace.xl,
            SqSpace.xxxl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (widget.onBackToWelcome != null)
                          SqCircleButton(
                            icon: SqIcons.back,
                            tooltip: sw ? 'Rudi' : 'Back',
                            onTap: _busy ? null : widget.onBackToWelcome,
                          ),
                        const Spacer(),
                        Material(
                          color: SqColors.controlFill,
                          shape: const StadiumBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _busy
                                ? null
                                : () =>
                                    store.setLanguageCode(sw ? 'en' : 'sw'),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 40),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.language_rounded,
                                        size: 17, color: SqColors.ink),
                                    const SizedBox(width: 6),
                                    Text(
                                      sw ? 'SW' : 'EN',
                                      style: SqText.label.copyWith(fontSize: 14),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: SqSpace.xxxl),
                    Text(
                      sw ? 'Ingia' : 'Sign in',
                      style: SqText.pageTitle.copyWith(fontSize: 28),
                    ),
                    const SizedBox(height: SqSpace.xxl),
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: SqColors.negativeBg,
                          borderRadius: BorderRadius.circular(SqRadius.md),
                        ),
                        child: Text(
                          _error!,
                          style: SqText.rowSubtitle.copyWith(
                            color: SqColors.negativeFg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      (sw ? 'JINA LA MTUMIAJI AU SIMU' : 'USERNAME OR PHONE'),
                      style: SqText.sectionLabel,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _identifierCtrl,
                      enabled: !_busy,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9._+\-@\s]'),
                        ),
                      ],
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: InputDecoration(
                        hintText: sw
                            ? 'Jina la mtumiaji au 0712 345 678'
                            : 'Username or phone number',
                      ),
                      validator: (v) {
                        final text = (v ?? '').trim();
                        if (text.isEmpty) {
                          return sw
                              ? 'Weka jina la mtumiaji au namba ya simu'
                              : 'Enter your username or phone number';
                        }
                        if (text.replaceFirst(RegExp(r'^@+'), '').contains('@')) {
                          return sw
                              ? 'Ingia kwa jina la mtumiaji au namba ya simu pekee'
                              : 'Sign in using username or phone number only';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: SqSpace.lg),
                    Text(
                      strings.password.toUpperCase(),
                      style: SqText.sectionLabel,
                    ),
                    const SizedBox(height: SqSpace.sm),
                    TextFormField(
                      controller: _passwordCtrl,
                      enabled: !_busy,
                      obscureText: _obscure,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: InputDecoration(
                        hintText: strings.enterPassword,
                        suffixIcon: IconButton(
                          tooltip: _obscure
                              ? (sw ? 'Onyesha nenosiri' : 'Show password')
                              : (sw ? 'Ficha nenosiri' : 'Hide password'),
                          onPressed: _busy
                              ? null
                              : () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                            color: SqColors.inkMuted,
                          ),
                        ),
                      ),
                      validator: (v) =>
                          (v ?? '').isEmpty ? strings.passwordRequired : null,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : widget.onForgotPassword,
                        child: Text(
                          strings.forgotPassword,
                          style: SqText.rowSubtitle.copyWith(
                            color: SqColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: SqSpace.xxl),
                    SqPrimaryPillButton(
                      label: strings.signIn,
                      busy: _busy,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: SqSpace.md),
                    SqSecondaryPillButton(
                      label: sw ? 'Fungua akaunti mpya' : 'Create account',
                      onPressed: _busy ? null : widget.onCreateAccount,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
