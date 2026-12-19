import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/aza_pos_api_client.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';

enum CustomerAuthMode { signIn, createAccount }

/// Opens the full-screen real backend Customer Sign In / Create Account flow.
/// Returns `true` when the shopper finishes signing in or creating an account.
Future<bool> openCustomerAuthScreen(
  BuildContext context, {
  CustomerAuthMode initialMode = CustomerAuthMode.signIn,
}) async {
  final res = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => CustomerAuthScreen(initialMode: initialMode),
    ),
  );
  return res == true;
}

/// Real production Sign In & Create Account screen connected directly to
/// `POST /marketplace/auth/login` and `POST /marketplace/auth/register`
/// on the shared Aza PHP backend.
class CustomerAuthScreen extends StatefulWidget {
  const CustomerAuthScreen({
    super.key,
    this.initialMode = CustomerAuthMode.signIn,
  });

  final CustomerAuthMode initialMode;

  @override
  State<CustomerAuthScreen> createState() => _CustomerAuthScreenState();
}

class _CustomerAuthScreenState extends State<CustomerAuthScreen> {
  late CustomerAuthMode _mode = widget.initialMode;
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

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

  void _switchMode(CustomerAuthMode next) {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = next;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final state = context.read<MarketplaceState>();
    final sw = state.isSwahili;

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text;
    final digits = phone.replaceAll(RegExp(r'\D'), '');

    if (_mode == CustomerAuthMode.createAccount && name.isEmpty) {
      setState(
        () => _error = sw ? 'Weka jina lako kamili' : 'Enter your full name',
      );
      return;
    }
    if (digits.length < 9) {
      setState(
        () => _error = sw
            ? 'Weka namba sahihi ya simu (mf. 0712 345 678)'
            : 'Enter a valid phone number (e.g. 0712 345 678)',
      );
      return;
    }
    if (password.isEmpty) {
      setState(
        () => _error = sw ? 'Weka nenosiri lako' : 'Enter your password',
      );
      return;
    }
    if (_mode == CustomerAuthMode.createAccount && password.length < 6) {
      setState(
        () => _error = sw
            ? 'Nenosiri lazima liwe na herufi 6 au zaidi'
            : 'Password must be at least 6 characters',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_mode == CustomerAuthMode.createAccount) {
        await state.registerCustomerAccount(
          name: name,
          phone: phone,
          password: password,
        );
        if (!mounted) return;
        showAzaToast(
          context,
          sw ? 'Akaunti imeundwa kwa mafanikio' : 'Account created',
        );
      } else {
        await state.signInCustomerAccount(
          phone: phone,
          password: password,
        );
        if (!mounted) return;
        showAzaToast(
          context,
          sw ? 'Umeingia kwa mafanikio' : 'Signed in',
        );
      }
      Navigator.of(context).pop(true);
    } on AzaApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = sw
              ? 'Imeshindikana kuunganisha na seva. Angalia mtandao na ujaribu tena.'
              : 'Unable to reach server. Check your internet connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openForgotPassword() async {
    if (_busy) return;
    final initialPhone = _phoneCtrl.text.trim();
    final resetDone = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CustomerForgotPasswordScreen(
          initialPhone: initialPhone,
        ),
      ),
    );
    if (resetDone == true && mounted) {
      setState(() {
        _mode = CustomerAuthMode.signIn;
        _passwordCtrl.clear();
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final isCreate = _mode == CustomerAuthMode.createAccount;

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      AzaCircleButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: sw ? 'Rudi' : 'Back',
                        onTap: _busy
                            ? null
                            : () => Navigator.of(context).pop(false),
                      ),
                      const Spacer(),
                      Material(
                        color: MarketplaceTheme.controlFill,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _busy ? null : state.toggleLanguage,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.language_rounded,
                                  size: 15,
                                  color: MarketplaceTheme.ink,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  sw ? 'SW' : 'EN',
                                  style: AzaText.label.copyWith(fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/app_logo.png',
                        width: 34,
                        height: 34,
                        errorBuilder: (_, _, _) => const Icon(
                          AzaIcons.shopActive,
                          size: 28,
                          color: MarketplaceTheme.ink,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text('Aza Market', style: AzaText.modalTitle),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isCreate
                        ? (sw ? 'Fungua akaunti' : 'Create account')
                        : (sw ? 'Ingia' : 'Sign in'),
                    style: AzaText.pageTitle.copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isCreate
                        ? (sw
                            ? 'Hifadhi anwani zako, fuatilia oda na upakue risiti za PDF.'
                            : 'Save delivery addresses, track live orders, and keep your receipts.')
                        : (sw
                            ? 'Ingia kwa namba yako ya simu ili kuona oda na vitu ulivyohifadhi.'
                            : 'Use your phone number to access your orders and saved items.'),
                    style: AzaText.rowSubtitle.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 22),

                  if (_error != null) ...[
                    _AuthErrorBanner(message: _error!),
                    const SizedBox(height: 16),
                  ],

                  if (isCreate) ...[
                    Text(
                      sw ? 'JINA KAMILI' : 'FULL NAME',
                      style: AzaText.sectionLabel,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey<String>('auth-name'),
                      controller: _nameCtrl,
                      enabled: !_busy,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: InputDecoration(
                        hintText: sw ? 'Mfano: Amina Hassan' : 'Full name',
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Text(
                    sw ? 'NAMBA YA SIMU' : 'PHONE NUMBER',
                    style: AzaText.sectionLabel,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey<String>('auth-phone'),
                    controller: _phoneCtrl,
                    enabled: !_busy,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration: InputDecoration(
                      hintText:
                          sw ? '0712 345 678' : '0712 345 678 or +255...',
                    ),
                  ),
                  const SizedBox(height: 16),

                  Text(
                    sw ? 'NENOSIRI' : 'PASSWORD',
                    style: AzaText.sectionLabel,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey<String>('auth-password'),
                    controller: _passwordCtrl,
                    enabled: !_busy,
                    obscureText: _obscure,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    decoration: InputDecoration(
                      hintText: sw ? 'Weka nenosiri' : 'Enter password',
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
                          color: MarketplaceTheme.subInk,
                        ),
                      ),
                    ),
                  ),

                  if (isCreate) ...[
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: _passwordCtrl,
                      builder: (context, _) => AzaPasswordStrengthIndicator(
                        password: _passwordCtrl.text,
                        isSwahili: sw,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ] else ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : _openForgotPassword,
                        child: Text(
                          sw ? 'Umesahau nenosiri?' : 'Forgot password?',
                          style: AzaText.rowSubtitle.copyWith(
                            color: MarketplaceTheme.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  AzaPrimaryPillButton(
                    busy: _busy,
                    label: isCreate
                        ? (sw ? 'Fungua akaunti' : 'Create account')
                        : (sw ? 'Ingia' : 'Sign in'),
                    onPressed: _busy ? null : _submit,
                  ),
                  const SizedBox(height: 12),
                  AzaSecondaryPillButton(
                    label: isCreate
                        ? (sw
                            ? 'Una akaunti tayari? Ingia'
                            : 'Already have an account? Sign in')
                        : (sw ? 'Fungua akaunti mpya' : 'Create account'),
                    onPressed: _busy
                        ? null
                        : () => _switchMode(
                              isCreate
                                  ? CustomerAuthMode.signIn
                                  : CustomerAuthMode.createAccount,
                            ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Supporting screen for SMS OTP Forgot Password reset connected to
/// `/marketplace/auth/otp/send`, `/marketplace/auth/otp/verify`, and
/// `/marketplace/auth/reset-password`.
class CustomerForgotPasswordScreen extends StatefulWidget {
  const CustomerForgotPasswordScreen({
    super.key,
    this.initialPhone = '',
  });

  final String initialPhone;

  @override
  State<CustomerForgotPasswordScreen> createState() =>
      _CustomerForgotPasswordScreenState();
}

class _CustomerForgotPasswordScreenState
    extends State<CustomerForgotPasswordScreen> {
  late final TextEditingController _phoneCtrl =
      TextEditingController(text: widget.initialPhone);
  final TextEditingController _otpCtrl = TextEditingController();
  final TextEditingController _newPassCtrl = TextEditingController();

  int _step = 0; // 0 = phone, 1 = 6-digit OTP, 2 = new password
  String _resetToken = '';
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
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

  Future<void> _requestCode() async {
    if (_busy) return;
    final state = context.read<MarketplaceState>();
    final sw = state.isSwahili;
    final phone = _phoneCtrl.text.trim();
    if (phone.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(
        () => _error =
            sw ? 'Weka namba sahihi ya simu' : 'Enter a valid phone number',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.sendCustomerPasswordResetOtp(phone);
      if (!mounted) return;
      _startCooldown();
      setState(() => _step = 1);
      showAzaToast(
        context,
        sw ? 'Namba ya uthibitisho imetumwa' : 'Verification code sent via SMS',
      );
    } on AzaApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = sw
              ? 'Imeshindikana kutuma namba ya uthibitisho.'
              : 'Could not send verification code.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_busy) return;
    final state = context.read<MarketplaceState>();
    final sw = state.isSwahili;
    final code = _otpCtrl.text.trim();
    if (code.length != 6) {
      setState(
        () => _error = sw
            ? 'Weka tarakimu 6 za uthibitisho'
            : 'Enter the 6-digit verification code',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = await state.verifyCustomerPasswordResetOtp(
        _phoneCtrl.text.trim(),
        code,
      );
      if (!mounted) return;
      setState(() {
        _resetToken = token;
        _step = 2;
      });
    } on AzaApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = sw
              ? 'Imeshindikana kuthibitisha namba.'
              : 'Could not verify code.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveNewPassword() async {
    if (_busy) return;
    final state = context.read<MarketplaceState>();
    final sw = state.isSwahili;
    final newPass = _newPassCtrl.text;
    if (newPass.length < 6) {
      setState(
        () => _error = sw
            ? 'Nenosiri liwe na herufi 6 au zaidi'
            : 'Password must be at least 6 characters',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.resetCustomerPassword(
        phone: _phoneCtrl.text.trim(),
        resetToken: _resetToken,
        newPassword: newPass,
      );
      if (!mounted) return;
      showAzaToast(
        context,
        sw
            ? 'Nenosiri limebadilishwa. Ingia sasa.'
            : 'Password updated. Please sign in.',
      );
      Navigator.of(context).pop(true);
    } on AzaApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = sw
              ? 'Imeshindikana kubadilisha nenosiri.'
              : 'Could not reset password.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = context.select<MarketplaceState, bool>((s) => s.isSwahili);

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            AzaTopBar(
              title: sw ? 'weka upya nenosiri' : 'Reset password',
              leading: AzaCircleButton(
                icon: Icons.arrow_back_rounded,
                onTap: _busy
                    ? null
                    : () {
                        if (_step > 0) {
                          setState(() {
                            _step--;
                            _error = null;
                          });
                        } else {
                          Navigator.of(context).pop(false);
                        }
                      },
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  if (_error != null) ...[
                    _AuthErrorBanner(message: _error!),
                    const SizedBox(height: 16),
                  ],
                  if (_step == 0) ...[
                    Text(
                      sw
                          ? 'Weka namba ya simu uliyotumia kufungua akaunti upokee SMS ya uthibitisho.'
                          : 'Enter the phone number linked to your account to receive a 6-digit SMS code.',
                      style: AzaText.rowSubtitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _phoneCtrl,
                      enabled: !_busy,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: sw ? 'Namba ya simu' : 'Phone number',
                        hintText: '0712 345 678',
                      ),
                    ),
                    const SizedBox(height: 20),
                    AzaPrimaryPillButton(
                      busy: _busy,
                      label: sw ? 'Tuma namba ya SMS' : 'Send verification code',
                      onPressed: _busy ? null : _requestCode,
                    ),
                  ] else if (_step == 1) ...[
                    Text(
                      sw
                          ? 'Ingiza tarakimu 6 zilizotumwa kwenye ${_phoneCtrl.text.trim()}.'
                          : 'Enter the 6-digit code sent to ${_phoneCtrl.text.trim()}.',
                      style: AzaText.rowSubtitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _otpCtrl,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText:
                            sw ? 'Namba ya uthibitisho (OTP)' : '6-digit code',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 20),
                    AzaPrimaryPillButton(
                      busy: _busy,
                      label: sw ? 'Thibitisha namba' : 'Verify code',
                      onPressed: _busy ? null : _verifyCode,
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: (_busy || _resendSeconds > 0)
                            ? null
                            : _requestCode,
                        child: Text(
                          _resendSeconds > 0
                              ? (sw
                                  ? 'Tuma tena baada ya ${_resendSeconds}s'
                                  : 'Resend code in ${_resendSeconds}s')
                              : (sw ? 'Tuma tena SMS' : 'Resend code'),
                        ),
                      ),
                    ),
                  ] else ...[
                    Text(
                      sw
                          ? 'Chagua nenosiri jipya la akaunti yako.'
                          : 'Choose a new password for your account.',
                      style: AzaText.rowSubtitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _newPassCtrl,
                      enabled: !_busy,
                      obscureText: _obscure,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: sw ? 'Nenosiri jipya' : 'New password',
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: _newPassCtrl,
                      builder: (context, _) => AzaPasswordStrengthIndicator(
                        password: _newPassCtrl.text,
                        isSwahili: sw,
                      ),
                    ),
                    const SizedBox(height: 22),
                    AzaPrimaryPillButton(
                      busy: _busy,
                      label: sw ? 'Hifadhi nenosiri' : 'Save new password',
                      onPressed: _busy ? null : _saveNewPassword,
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

/// Supporting screen for signed-in customers to change their password against
/// `POST /marketplace/customer/change-password`.
class CustomerChangePasswordScreen extends StatefulWidget {
  const CustomerChangePasswordScreen({super.key});

  @override
  State<CustomerChangePasswordScreen> createState() =>
      _CustomerChangePasswordScreenState();
}

class _CustomerChangePasswordScreenState
    extends State<CustomerChangePasswordScreen> {
  final TextEditingController _currentCtrl = TextEditingController();
  final TextEditingController _nextCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _nextCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final state = context.read<MarketplaceState>();
    final sw = state.isSwahili;

    if (_currentCtrl.text.isEmpty) {
      setState(
        () => _error =
            sw ? 'Weka nenosiri la sasa' : 'Enter your current password',
      );
      return;
    }
    if (_nextCtrl.text.length < 6) {
      setState(
        () => _error = sw
            ? 'Nenosiri jipya liwe na herufi 6 au zaidi'
            : 'New password must be at least 6 characters',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.changeCustomerPassword(
        currentPassword: _currentCtrl.text,
        newPassword: _nextCtrl.text,
      );
      if (!mounted) return;
      showAzaToast(
        context,
        sw ? 'Nenosiri limebadilishwa' : 'Password updated',
      );
      Navigator.of(context).pop();
    } on AzaApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = sw
              ? 'Imeshindikana kubadilisha nenosiri.'
              : 'Could not update password.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = context.select<MarketplaceState, bool>((s) => s.isSwahili);

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            AzaTopBar(
              title: sw ? 'Badilisha nenosiri' : 'Change password',
              leading: AzaCircleButton(
                icon: Icons.arrow_back_rounded,
                onTap: _busy ? null : () => Navigator.of(context).pop(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  if (_error != null) ...[
                    _AuthErrorBanner(message: _error!),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _currentCtrl,
                    enabled: !_busy,
                    obscureText: _obscureCurrent,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: sw ? 'Nenosiri la sasa' : 'Current password',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureCurrent = !_obscureCurrent),
                        icon: Icon(
                          _obscureCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nextCtrl,
                    enabled: !_busy,
                    obscureText: _obscureNext,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: sw ? 'Nenosiri jipya' : 'New password',
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscureNext = !_obscureNext),
                        icon: Icon(
                          _obscureNext
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListenableBuilder(
                    listenable: _nextCtrl,
                    builder: (context, _) => AzaPasswordStrengthIndicator(
                      password: _nextCtrl.text,
                      isSwahili: sw,
                    ),
                  ),
                  const SizedBox(height: 24),
                  AzaPrimaryPillButton(
                    busy: _busy,
                    label: sw ? 'Hifadhi nenosiri' : 'Update password',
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

/// Live 3-bar password strength indicator matching Aza POS's `SqPasswordStrengthIndicator`.
class AzaPasswordStrengthIndicator extends StatelessWidget {
  const AzaPasswordStrengthIndicator({
    super.key,
    required this.password,
    required this.isSwahili,
  });

  final String password;
  final bool isSwahili;

  static int scoreFor(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 10) score++;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    final hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(password);
    if ((hasLetter && hasDigit) || hasSymbol) score++;
    return score.clamp(1, 3);
  }

  @override
  Widget build(BuildContext context) {
    final sw = isSwahili;
    final hasLen = password.length >= 6;
    final hasMix = RegExp(r'[A-Za-z]').hasMatch(password) &&
        (RegExp(r'[0-9]').hasMatch(password) ||
            RegExp(r'[^A-Za-z0-9]').hasMatch(password));
    final score = scoreFor(password);

    final Color barColor = switch (score) {
      1 => MarketplaceTheme.danger,
      2 => MarketplaceTheme.warningFg,
      3 => MarketplaceTheme.positiveFg,
      _ => MarketplaceTheme.border,
    };
    final String strengthLabel = switch (score) {
      1 => sw ? 'Dhaifu' : 'Weak',
      2 => sw ? 'Wastani' : 'Good',
      3 => sw ? 'Imara' : 'Strong',
      _ => '',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (password.isNotEmpty) ...[
          Row(
            children: [
              for (var i = 1; i <= 3; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= score ? barColor : MarketplaceTheme.pillFill,
                      borderRadius: BorderRadius.circular(AzaRadius.pill),
                    ),
                  ),
                ),
                if (i < 3) const SizedBox(width: 6),
              ],
              const SizedBox(width: 10),
              Text(
                strengthLabel,
                style: AzaText.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        _PasswordRuleRow(
          met: hasLen,
          label: sw ? 'Herufi 6 au zaidi' : 'At least 6 characters',
        ),
        const SizedBox(height: 6),
        _PasswordRuleRow(
          met: hasMix,
          label: sw
              ? 'Mchanganyiko wa herufi na namba au alama'
              : 'Mix of letters and numbers or symbols',
        ),
      ],
    );
  }
}

class _PasswordRuleRow extends StatelessWidget {
  const _PasswordRuleRow({required this.met, required this.label});

  final bool met;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 16,
          color: met
              ? MarketplaceTheme.positiveFg
              : MarketplaceTheme.inkTertiary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: AzaText.rowSubtitle.copyWith(
              fontSize: 12.5,
              color: met ? MarketplaceTheme.ink : MarketplaceTheme.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MarketplaceTheme.negativeBg,
        borderRadius: BorderRadius.circular(AzaRadius.md),
      ),
      child: Text(
        message,
        style: AzaText.rowSubtitle.copyWith(
          color: MarketplaceTheme.danger,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
