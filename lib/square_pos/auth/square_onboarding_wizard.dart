import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/php_api_client.dart';
import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_password_strength.dart';

/// Fast, single-screen first-time store creation for Aza POS.
/// No multi-step wizard: enter store name, pick business type, enter owner
/// details, tap once, and land straight on Checkout ready to sell.
class SquareOnboardingWizard extends StatefulWidget {
  const SquareOnboardingWizard({
    super.key,
    required this.onFinished,
    required this.onBackToWelcome,
    this.initialStep = 0,
  });

  final VoidCallback onFinished;
  final VoidCallback onBackToWelcome;
  final int initialStep;

  @override
  State<SquareOnboardingWizard> createState() => _SquareOnboardingWizardState();
}

class _SquareOnboardingWizardState extends State<SquareOnboardingWizard> {
  final _storeNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _awaitingOtp = false;
  bool _obscurePass = true;
  bool _busy = false;
  String? _error;
  int _resendSeconds = 0;
  Timer? _otpTimer;

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    _storeNameCtrl.text = store.profile.storeName;
    _ownerNameCtrl.text = store.profile.ownerName;
    _phoneCtrl.text = store.profile.contactNumber;
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _storeNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startOtpCountdown() {
    _otpTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (t) {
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

  void _goBack() {
    setState(() => _error = null);
    if (_awaitingOtp) {
      setState(() => _awaitingOtp = false);
      return;
    }
    widget.onBackToWelcome();
  }

  Future<void> _applyStoreProfileAndFinish(
    PosLocalStore store, {
    required String storeName,
    required String ownerName,
    required String phone,
  }) async {
    await store.updateProfile(
      store.profile.copyWith(
        storeName: storeName,
        ownerName: ownerName,
        contactNumber: phone,
      ),
    );
    if (store.stores.isNotEmpty) {
      final active = store.stores.firstWhere(
        (s) => s.id == store.activeStoreId,
        orElse: () => store.stores.first,
      );
      await store.saveStore(
        active.copyWith(
          name: storeName,
          contact: phone,
        ),
      );
    }
    await store.markOnboardingComplete();
    if (mounted) widget.onFinished();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final storeName = _storeNameCtrl.text.trim();
    final ownerName = _ownerNameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text;
    final confirm = _confirmCtrl.text;

    if (!_awaitingOtp) {
      if (storeName.isEmpty) {
        setState(() => _error =
            sw ? 'Weka jina la duka au biashara yako' : 'Enter your store name');
        return;
      }
      if (ownerName.isEmpty) {
        setState(
            () => _error = sw ? 'Weka jina lako kamili' : 'Enter your full name');
        return;
      }
      if (phone.replaceAll(RegExp(r'\D'), '').length < 8) {
        setState(() => _error =
            sw ? 'Weka namba sahihi ya simu' : 'Enter a valid phone number');
        return;
      }
      if (!store.isLoggedIn && password.length < 6) {
        setState(() => _error = sw
            ? 'Nenosiri liwe na herufi 6 au zaidi'
            : 'Password must be at least 6 characters');
        return;
      }
      if (!store.isLoggedIn && password != confirm) {
        setState(() => _error =
            sw ? 'Manenosiri hayafanani' : 'Passwords do not match');
        return;
      }
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (store.isLoggedIn) {
        await _applyStoreProfileAndFinish(
          store,
          storeName: storeName,
          ownerName: ownerName,
          phone: phone,
        );
        return;
      }

      final useCloudOtp =
          store.staffMembers.isNotEmpty && store.cloudApi != null;

      if (!useCloudOtp) {
        final ok = await store.register(
          name: ownerName,
          phone: phone,
          password: password,
        );
        if (!mounted) return;
        if (!ok) {
          setState(() {
            _error = store.lastAuthError == 'phone_taken'
                ? (sw
                    ? 'Namba hii ya simu tayari imesajiliwa'
                    : 'This phone number is already registered')
                : (store.lastAuthError ??
                    (sw
                        ? 'Imeshindikana kuunda duka'
                        : 'Could not create store'));
          });
          return;
        }
        await _applyStoreProfileAndFinish(
          store,
          storeName: storeName,
          ownerName: ownerName,
          phone: phone,
        );
        return;
      }

      final api = store.cloudApi!;
      if (!_awaitingOtp) {
        final res = await api.sendOtp(phone, purpose: 'register');
        final sent = (res['data'] as Map?)?['sent'] == true;
        if (!mounted) return;
        if (sent) {
          _startOtpCountdown();
          setState(() => _awaitingOtp = true);
          showSqToast(
            context,
            sw ? 'Namba ya SMS imetumwa' : 'Verification code sent',
          );
        } else {
          setState(() => _error = sw
              ? 'Imeshindikana kutuma SMS.'
              : 'Could not send verification code.');
        }
      } else {
        final code = _otpCtrl.text.trim();
        if (code.length != 6) {
          setState(() => _error = sw
              ? 'Ingiza tarakimu 6 za SMS'
              : 'Enter the 6-digit verification code');
          return;
        }
        final otpToken = await api.verifyOtp(phone, code);
        final ok = await store.registerLive(
          name: ownerName,
          phone: phone,
          password: password,
          otpToken: otpToken,
        );
        if (!mounted) return;
        if (!ok) {
          setState(() => _error = store.lastAuthError ??
              (sw ? 'Usajili umeshindikana' : 'Registration failed'));
          return;
        }
        await _applyStoreProfileAndFinish(
          store,
          storeName: storeName,
          ownerName: ownerName,
          phone: phone,
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = sw
            ? 'Tatizo la muunganisho. Jaribu tena.'
            : 'Connection error. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            SqTopBar(
              title: _awaitingOtp
                  ? (sw ? 'Thibitisha simu' : 'Verify phone')
                  : (sw ? 'Fungua duka lako' : 'Create your store'),
              showBack: true,
              onBack: _busy ? null : _goBack,
            ),
            Expanded(
              child: _awaitingOtp
                  ? _buildOtpView(sw)
                  : _buildQuickStartForm(store, sw),
            ),
            Container(
              decoration: BoxDecoration(
                color: SqColors.canvas,
                border: Border(top: BorderSide(color: SqColors.divider)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SqPrimaryPillButton(
                busy: _busy,
                label: _awaitingOtp
                    ? (sw ? 'Thibitisha na anza kuuza' : 'Verify & start selling')
                    : (sw
                        ? 'Fungua duka na anza kuuza'
                        : 'Create store & start selling'),
                onPressed: _busy ? null : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickStartForm(PosLocalStore store, bool sw) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        SqSpace.xl,
        SqSpace.xl,
        SqSpace.xl,
        SqSpace.xxxl,
      ),
      children: [
        Text(
          sw ? 'Anza kwa sekunde chache' : 'Set up in seconds',
          style: SqText.pageTitle.copyWith(fontSize: 25),
        ),
        const SizedBox(height: 6),
        Text(
          sw
              ? 'Weka taarifa muhimu tu ili uanze kuuza mara moja. Mipangilio mingine inaweza kuwekwa baadaye.'
              : 'Just the essentials to open your register right away. You can adjust tax, hours, or printers anytime later.',
          style: SqText.rowSubtitle.copyWith(fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: SqSpace.xl),
        if (_error != null) ...[
          _ErrorBanner(message: _error!),
          const SizedBox(height: SqSpace.lg),
        ],
        TextField(
          key: const ValueKey('quick-store-name'),
          controller: _storeNameCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Jina la duka / biashara *' : 'Store / Business name *',
            hintText: sw ? 'mf. GreenLeaf Mart' : 'e.g. GreenLeaf Mart',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('quick-owner-name'),
          controller: _ownerNameCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Jina lako kamili *' : 'Your full name *',
            hintText: sw ? 'mf. Amina Hassan' : 'e.g. Amina Hassan',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('quick-phone'),
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          textInputAction:
              store.isLoggedIn ? TextInputAction.done : TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Namba ya simu *' : 'Phone number *',
            hintText: '+255 7XX XXX XXX',
          ),
        ),
        if (!store.isLoggedIn) ...[
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('wizard-password'),
            controller: _passwordCtrl,
            obscureText: _obscurePass,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: sw ? 'Nenosiri *' : 'Password *',
              suffixIcon: IconButton(
                tooltip: _obscurePass
                    ? (sw ? 'Onyesha nenosiri' : 'Show password')
                    : (sw ? 'Ficha nenosiri' : 'Hide password'),
                onPressed: () => setState(() => _obscurePass = !_obscurePass),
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
            key: const ValueKey('wizard-confirm-password'),
            controller: _confirmCtrl,
            obscureText: _obscurePass,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: sw ? 'Thibitisha nenosiri *' : 'Confirm password *',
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
        ],
      ],
    );
  }

  Widget _buildOtpView(bool sw) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        SqSpace.xl,
        SqSpace.xl,
        SqSpace.xl,
        SqSpace.xxxl,
      ),
      children: [
        Text(
          sw ? 'Thibitisha namba yako' : 'Verify your phone',
          style: SqText.pageTitle.copyWith(fontSize: 25),
        ),
        const SizedBox(height: 6),
        Text(
          '${sw ? 'Tarakimu 6 zimetumwa kwa' : 'Enter the 6-digit code sent to'} ${_phoneCtrl.text.trim()}',
          style: SqText.rowSubtitle.copyWith(fontSize: 14.5),
        ),
        const SizedBox(height: SqSpace.xl),
        if (_error != null) ...[
          _ErrorBanner(message: _error!),
          const SizedBox(height: SqSpace.lg),
        ],
        TextField(
          key: const ValueKey('wizard-otp'),
          controller: _otpCtrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          style: SqText.displayAmount.copyWith(fontSize: 28),
          decoration: InputDecoration(
            labelText: sw ? 'Namba ya SMS (tarakimu 6)' : '6-digit code',
            counterText: '',
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _resendSeconds > 0 || _busy ? null : _submit,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(
              _resendSeconds > 0
                  ? (sw
                      ? 'Tuma tena baada ya sekunde $_resendSeconds'
                      : 'Resend code in ${_resendSeconds}s')
                  : (sw ? 'Tuma namba tena' : 'Resend code'),
              style: SqText.label.copyWith(
                color: _resendSeconds > 0
                    ? SqColors.inkMuted
                    : SqColors.accentBlue,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SqColors.negativeBg,
        borderRadius: BorderRadius.circular(SqRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded,
              size: 18, color: SqColors.negativeFg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: SqText.rowSubtitle.copyWith(
                color: SqColors.negativeFg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
