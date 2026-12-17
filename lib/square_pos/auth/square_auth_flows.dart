import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/php_api_client.dart';
import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_password_strength.dart';

/// Brand-new 100% Square POS Mobile First-Time Owner Setup screen.
class SquareOwnerSetupScreen extends StatefulWidget {
  const SquareOwnerSetupScreen({
    super.key,
    required this.onComplete,
    required this.onBack,
  });

  final VoidCallback onComplete;
  final VoidCallback onBack;

  @override
  State<SquareOwnerSetupScreen> createState() => _SquareOwnerSetupScreenState();
}

class _SquareOwnerSetupScreenState extends State<SquareOwnerSetupScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final pass = _passwordCtrl.text;

    if (name.isEmpty) {
      setState(() => _error = sw ? 'Weka jina lako' : 'Enter your full name');
      return;
    }
    if (phone.replaceAll(RegExp(r'\D'), '').length < 8) {
      setState(
          () => _error = sw ? 'Weka namba sahihi ya simu' : 'Enter a valid phone');
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = sw
          ? 'Nenosiri liwe na herufi 6 au zaidi'
          : 'Password must be at least 6 characters');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await store.register(name: name, phone: phone, password: pass);
      if (!mounted) return;
      if (ok) {
        widget.onComplete();
      } else {
        setState(() => _error = store.lastAuthError ??
            (sw ? 'Imeshindikana kuunda akaunti' : 'Could not create account'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = sw
            ? 'Hitilafu ya mtandao. Jaribu tena.'
            : 'Connection error. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            SqTopBar(
              title: sw ? 'Anza biashara' : 'Set up your business',
              showBack: true,
              onBack: widget.onBack,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  SqSpace.xl,
                  SqSpace.xl,
                  SqSpace.xl,
                  SqSpace.xxxl,
                ),
                children: [
                  Text(
                    sw ? 'Akaunti ya Mmiliki' : 'Create owner account',
                    style: SqText.pageTitle.copyWith(fontSize: 24),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sw
                        ? 'Mtumiaji wa kwanza kwenye kifaa hiki anakuwa mmiliki wa duka.'
                        : 'The first account created on this device becomes the store owner.',
                    style: SqText.rowSubtitle.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: SqSpace.xl),
                  if (_error != null) ...[
                    _AuthErrorBanner(message: _error!),
                    const SizedBox(height: SqSpace.lg),
                  ],
                  TextField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: sw ? 'Jina kamili' : 'Full name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: sw ? 'Namba ya simu' : 'Phone number',
                      hintText: '+255 7XX XXX XXX',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('owner-password'),
                    controller: _passwordCtrl,
                    obscureText: _obscure,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: sw ? 'Nenosiri' : 'Password',
                      suffixIcon: IconButton(
                        tooltip: _obscure
                            ? (sw ? 'Onyesha nenosiri' : 'Show password')
                            : (sw ? 'Ficha nenosiri' : 'Hide password'),
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: SqSpace.md),
                  ListenableBuilder(
                    listenable: _passwordCtrl,
                    builder: (context, _) => SqPasswordStrengthIndicator(
                      password: _passwordCtrl.text,
                      isSwahili: sw,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SqPrimaryPillButton(
                    label: _busy
                        ? (sw ? 'Inaunda…' : 'Creating…')
                        : (sw ? 'Unda akaunti' : 'Create owner account'),
                    onPressed: _busy ? null : _submit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Brand-new 100% Square POS Mobile Create Account (SMS OTP) screen.
class SquareRegisterScreen extends StatefulWidget {
  const SquareRegisterScreen({
    super.key,
    required this.onBackToSignIn,
  });

  final VoidCallback onBackToSignIn;

  @override
  State<SquareRegisterScreen> createState() => _SquareRegisterScreenState();
}

class _SquareRegisterScreenState extends State<SquareRegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _otpStep = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _resendSeconds = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds > 1) {
        setState(() => _resendSeconds--);
      } else {
        t.cancel();
        setState(() => _resendSeconds = 0);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    if (!_otpStep) {
      if (_nameCtrl.text.trim().isEmpty) {
        setState(() => _error = sw ? 'Weka jina kamili' : 'Enter your name');
        return;
      }
      if (_phoneCtrl.text.trim().replaceAll(RegExp(r'\D'), '').length < 8) {
        setState(() => _error =
            sw ? 'Weka namba sahihi ya simu' : 'Enter a valid phone number');
        return;
      }
      if (_passwordCtrl.text.length < 6) {
        setState(() => _error = sw
            ? 'Nenosiri liwe na herufi 6 au zaidi'
            : 'Password must be at least 6 characters');
        return;
      }
      if (_passwordCtrl.text != _confirmCtrl.text) {
        setState(() =>
            _error = sw ? 'Manenosiri hayafanani' : 'Passwords do not match');
        return;
      }
    }

    final api = store.cloudApi;
    if (api == null) {
      setState(() => _error = sw
          ? 'Usajili unahitaji muunganisho wa intaneti.'
          : 'Registration requires an internet connection.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res =
          await api.sendOtp(_phoneCtrl.text.trim(), purpose: 'register');
      final sent = (res['data'] as Map?)?['sent'] == true;
      if (!mounted) return;
      if (sent) {
        _startTimer();
        setState(() => _otpStep = true);
        showSqToast(
          context,
          sw ? 'Namba ya uthibitisho imetumwa' : 'Verification code sent',
        );
      } else {
        setState(() => _error = sw
            ? 'Imeshindikana kutuma SMS.'
            : 'Could not send verification code.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = sw
            ? 'Hakuna muunganisho wa intaneti.'
            : 'No internet connection.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyAndRegister() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = sw
          ? 'Ingiza tarakimu 6 za uthibitisho'
          : 'Enter the 6-digit verification code');
      return;
    }
    final api = store.cloudApi;
    if (api == null) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final otpToken = await api.verifyOtp(_phoneCtrl.text.trim(), code);
      final ok = await store.registerLive(
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        password: _passwordCtrl.text,
        otpToken: otpToken,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => _error = store.lastAuthError ??
            (sw ? 'Usajili umeshindikana' : 'Registration failed'));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = sw
            ? 'Imeshindikana kuthibitisha namba.'
            : 'Could not verify code.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            SqTopBar(
              title: sw ? 'Fungua akaunti' : 'Create account',
              showBack: true,
              onBack: () {
                if (_otpStep) {
                  setState(() => _otpStep = false);
                } else {
                  widget.onBackToSignIn();
                }
              },
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  SqSpace.xl,
                  SqSpace.xl,
                  SqSpace.xl,
                  SqSpace.xxxl,
                ),
                children: [
                  if (_error != null) ...[
                    _AuthErrorBanner(message: _error!),
                    const SizedBox(height: SqSpace.lg),
                  ],
                  if (!_otpStep) ...[
                    TextField(
                      key: const ValueKey('reg-name'),
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina kamili' : 'Full name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('reg-phone'),
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: sw ? 'Namba ya simu' : 'Phone number',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('reg-password'),
                      controller: _passwordCtrl,
                      obscureText: _obscure,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nenosiri' : 'Password',
                        suffixIcon: IconButton(
                          tooltip: _obscure
                              ? (sw ? 'Onyesha nenosiri' : 'Show password')
                              : (sw ? 'Ficha nenosiri' : 'Hide password'),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: SqColors.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('reg-confirm'),
                      controller: _confirmCtrl,
                      obscureText: _obscure,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText:
                            sw ? 'Thibitisha nenosiri' : 'Confirm password',
                      ),
                    ),
                    const SizedBox(height: SqSpace.md),
                    ListenableBuilder(
                      listenable: Listenable.merge([_passwordCtrl, _confirmCtrl]),
                      builder: (context, _) => SqPasswordStrengthIndicator(
                        password: _passwordCtrl.text,
                        confirmPassword: _confirmCtrl.text,
                        isSwahili: sw,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SqPrimaryPillButton(
                      label: _busy
                          ? (sw ? 'Inatuma…' : 'Sending…')
                          : (sw ? 'Endelea' : 'Continue'),
                      onPressed: _busy ? null : _sendOtp,
                    ),
                  ] else ...[
                    Text(
                      sw ? 'Thibitisha simu yako' : 'Enter verification code',
                      style: SqText.pageTitle.copyWith(fontSize: 22),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${sw ? 'Imetumwa kwa' : 'Sent to'} ${_phoneCtrl.text.trim()}',
                      style: SqText.rowSubtitle,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      key: const ValueKey('reg-otp'),
                      controller: _otpCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: SqText.pageTitle,
                      decoration: InputDecoration(
                        labelText: sw ? 'Tarakimu 6 za SMS' : '6-digit code',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: SqSpace.xxl),
                    SqPrimaryPillButton(
                      label: _busy
                          ? (sw ? 'Inathibitisha…' : 'Verifying…')
                          : (sw ? 'Thibitisha na unda' : 'Verify & create'),
                      onPressed: _busy ? null : _verifyAndRegister,
                    ),
                    const SizedBox(height: SqSpace.md),
                    SqSecondaryPillButton(
                      label: _resendSeconds > 0
                          ? (sw
                              ? 'Tuma tena ($_resendSeconds s)'
                              : 'Resend code ($_resendSeconds s)')
                          : (sw ? 'Tuma tena' : 'Resend code'),
                      onPressed: _resendSeconds > 0 || _busy ? null : _sendOtp,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Brand-new 100% Square POS Mobile Reset Password screen.
class SquareResetPasswordScreen extends StatefulWidget {
  const SquareResetPasswordScreen({
    super.key,
    required this.onBackToSignIn,
  });

  final VoidCallback onBackToSignIn;

  @override
  State<SquareResetPasswordScreen> createState() =>
      _SquareResetPasswordScreenState();
}

class _SquareResetPasswordScreenState extends State<SquareResetPasswordScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  int _step = 0; // 0 = phone, 1 = otp, 2 = new password, 3 = done
  String? _resetToken;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final phone = _phoneCtrl.text.trim();
    if (phone.replaceAll(RegExp(r'\D'), '').length < 8) {
      setState(() => _error =
          sw ? 'Weka namba sahihi ya simu' : 'Enter a valid phone number');
      return;
    }
    final api = store.cloudApi;
    if (api == null) {
      setState(() => _error = sw
          ? 'Inahitaji muunganisho wa intaneti.'
          : 'Requires an internet connection.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await api.sendOtp(phone, purpose: 'reset');
      final sent = (res['data'] as Map?)?['sent'] == true;
      if (!mounted) return;
      if (sent) {
        setState(() => _step = 1);
      } else {
        setState(() => _error =
            sw ? 'Imeshindikana kutuma SMS.' : 'Could not send SMS.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            sw ? 'Hitilafu ya mtandao.' : 'Connection error.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final api = store.cloudApi;
    if (api == null) return;
    if (_otpCtrl.text.trim().length != 6) {
      setState(() => _error = sw
          ? 'Ingiza tarakimu 6 za uthibitisho'
          : 'Enter the 6-digit code');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token =
          await api.verifyOtp(_phoneCtrl.text.trim(), _otpCtrl.text.trim());
      if (!mounted) return;
      if (token.isNotEmpty) {
        setState(() {
          _resetToken = token;
          _step = 2;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            sw ? 'Namba si sahihi.' : 'Invalid verification code.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final api = store.cloudApi;
    if (api == null || _resetToken == null) return;
    if (_passCtrl.text.length < 6) {
      setState(() => _error = sw
          ? 'Nenosiri liwe na herufi 6 au zaidi'
          : 'Password must be at least 6 characters');
      return;
    }
    if (_passCtrl.text != _confirmCtrl.text) {
      setState(() =>
          _error = sw ? 'Manenosiri hayafanani' : 'Passwords do not match');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await api.resetPasswordWithOtp(
        phone: _phoneCtrl.text.trim(),
        resetToken: _resetToken!,
        newPassword: _passCtrl.text,
      );
      if (!mounted) return;
      if (ok) {
        setState(() => _step = 3);
      } else {
        setState(() => _error = sw
            ? 'Imeshindikana kubadilisha nenosiri.'
            : 'Could not reset password.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            SqTopBar(
              title: sw ? 'Weka upya nenosiri' : 'Reset password',
              showBack: true,
              onBack: widget.onBackToSignIn,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  SqSpace.xl,
                  SqSpace.xl,
                  SqSpace.xl,
                  SqSpace.xxxl,
                ),
                children: [
                  if (_error != null) ...[
                    _AuthErrorBanner(message: _error!),
                    const SizedBox(height: SqSpace.lg),
                  ],
                  if (_step == 0) ...[
                    TextField(
                      key: const ValueKey('reset-step-0-phone'),
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _sendOtp(),
                      decoration: InputDecoration(
                        labelText: sw ? 'Namba ya simu' : 'Phone number',
                        hintText: '0712 345 678',
                      ),
                    ),
                    const SizedBox(height: SqSpace.xxl),
                    SqPrimaryPillButton(
                      label: _busy
                          ? (sw ? 'Inatuma…' : 'Sending…')
                          : (sw ? 'Tuma namba ya SMS' : 'Send verification code'),
                      onPressed: _busy ? null : _sendOtp,
                    ),
                  ] else if (_step == 1) ...[
                    TextField(
                      key: const ValueKey('reset-step-1-otp'),
                      controller: _otpCtrl,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _verifyOtp(),
                      maxLength: 6,
                      style: SqText.pageTitle,
                      decoration: InputDecoration(
                        labelText: sw ? 'Tarakimu 6 za SMS' : '6-digit code',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: SqSpace.xxl),
                    SqPrimaryPillButton(
                      label: _busy
                          ? (sw ? 'Inathibitisha…' : 'Verifying…')
                          : (sw ? 'Thibitisha' : 'Verify code'),
                      onPressed: _busy ? null : _verifyOtp,
                    ),
                  ] else if (_step == 2) ...[
                    TextField(
                      key: const ValueKey('reset-step-2-pass'),
                      controller: _passCtrl,
                      obscureText: _obscurePass,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nenosiri jipya' : 'New password',
                        hintText: sw
                            ? 'Herufi, namba au alama (6+)'
                            : 'Letters, numbers & symbols (6+)',
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscurePass = !_obscurePass),
                          icon: Icon(
                            _obscurePass
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: SqColors.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('reset-step-2-confirm'),
                      controller: _confirmCtrl,
                      obscureText: _obscureConfirm,
                      enableSuggestions: false,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _resetPassword(),
                      decoration: InputDecoration(
                        labelText:
                            sw ? 'Thibitisha nenosiri' : 'Confirm password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: SqColors.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: SqSpace.md),
                    ListenableBuilder(
                      listenable: Listenable.merge([_passCtrl, _confirmCtrl]),
                      builder: (context, _) => SqPasswordStrengthIndicator(
                        password: _passCtrl.text,
                        confirmPassword: _confirmCtrl.text,
                        isSwahili: sw,
                      ),
                    ),
                    const SizedBox(height: SqSpace.xl),
                    SqPrimaryPillButton(
                      label: _busy
                          ? (sw ? 'Inahifadhi…' : 'Saving…')
                          : (sw ? 'Hifadhi nenosiri' : 'Save password'),
                      onPressed: _busy ? null : _resetPassword,
                    ),
                  ] else ...[
                    const SizedBox(height: 24),
                    const Center(child: SqCheckmarkCircle(size: 64)),
                    const SizedBox(height: 20),
                    Text(
                      sw ? 'Nenosiri limebadilishwa' : 'Password updated',
                      textAlign: TextAlign.center,
                      style: SqText.pageTitle,
                    ),
                    const SizedBox(height: 20),
                    SqPrimaryPillButton(
                      label: sw ? 'Rudi kuingia' : 'Back to Sign In',
                      onPressed: widget.onBackToSignIn,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SqColors.negativeBg,
        borderRadius: BorderRadius.circular(SqRadius.md),
      ),
      child: Text(
        message,
        style: SqText.rowSubtitle.copyWith(
          color: SqColors.negativeFg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
