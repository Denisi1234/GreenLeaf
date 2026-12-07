import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/php_api_client.dart';
import '../../service/pos_local_store.dart';
import '../../ui/products/inventory_product_item.dart';
import '../core/square_core.dart';
import '../items/square_item_editor_screen.dart';
import '../receipt/square_receipt_preview_screen.dart';

/// Authentic 4-step Square Point of Sale Mobile Onboarding Wizard:
/// Step 1: Create your account (Owner setup or Cloud OTP registration)
/// Step 2: Tell us about your business (Store name, location, phone, TIN)
/// Step 3: Choose your POS mode & defaults (Retail / Quick Service / Standard / Wholesale + VAT & Shift)
/// Step 4: Set up your register (Add first item, Pair Bluetooth printer, Open starting cash drawer)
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

enum _SquarePosMode { retail, quickService, standard, wholesale }

class _SquareOnboardingWizardState extends State<SquareOnboardingWizard> {
  static const int _totalSteps = 4;

  late int _step = widget.initialStep.clamp(0, _totalSteps - 1);

  // Step 1 — Account
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _awaitingOtp = false;
  bool _obscurePass = true;
  bool _accountCreated = false;
  int _resendSeconds = 0;
  Timer? _otpTimer;

  // Step 2 — Business Profile
  final _bizNameCtrl = TextEditingController();
  final _bizAddressCtrl = TextEditingController();
  final _bizPhoneCtrl = TextEditingController();
  final _bizTinCtrl = TextEditingController();

  // Step 3 — POS Mode & Store Defaults
  _SquarePosMode _mode = _SquarePosMode.retail;
  bool _enableVat = false;
  bool _requireShift = false;

  // Step 4 — Register readiness
  String? _firstItemAddedName;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    _bizNameCtrl.text = store.profile.storeName;
    _bizAddressCtrl.text = store.profile.physicalAddress;
    _bizPhoneCtrl.text = store.profile.contactNumber;
    _bizTinCtrl.text = store.profile.taxId;
    _enableVat = store.taxSettings.enabled;
    _requireShift = store.storePreferences.requireOpenShiftForSales;
    _accountCreated = store.isLoggedIn;
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _otpCtrl.dispose();
    _bizNameCtrl.dispose();
    _bizAddressCtrl.dispose();
    _bizPhoneCtrl.dispose();
    _bizTinCtrl.dispose();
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
    if (_step == 0 && _awaitingOtp) {
      setState(() => _awaitingOtp = false);
      return;
    }
    if (_step == 0) {
      widget.onBackToWelcome();
      return;
    }
    if (_step == 1 && _accountCreated) {
      // Account is already signed in; stay on Business setup or let user skip ahead.
      widget.onBackToWelcome();
      return;
    }
    setState(() => _step--);
  }

  // ── STEP 1: Create Account ────────────────────────────────────────────────
  Future<void> _submitAccount() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    if (_accountCreated) {
      setState(() => _step = 1);
      return;
    }

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text;
    final confirm = _confirmCtrl.text;

    if (!_awaitingOtp) {
      if (name.isEmpty) {
        setState(() => _error =
            sw ? 'Weka jina lako kamili' : 'Enter your full name');
        return;
      }
      if (phone.replaceAll(RegExp(r'\D'), '').length < 8) {
        setState(() => _error =
            sw ? 'Weka namba sahihi ya simu' : 'Enter a valid phone number');
        return;
      }
      if (password.length < 6) {
        setState(() => _error = sw
            ? 'Nenosiri liwe na herufi 6 au zaidi'
            : 'Password must be at least 6 characters');
        return;
      }
      if (password != confirm) {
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
      final useCloudOtp = store.staffMembers.isNotEmpty && store.cloudApi != null;

      if (!useCloudOtp) {
        // Local-first owner account setup (works 100% offline)
        final ok = await store.register(
          name: name,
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
                        ? 'Imeshindikana kuunda akaunti'
                        : 'Could not create account'));
          });
          return;
        }
        _prefillBusinessAfterAccount(name, phone);
        setState(() {
          _accountCreated = true;
          _step = 1;
        });
        return;
      }

      // Cloud OTP registration path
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
          name: name,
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
        _prefillBusinessAfterAccount(name, phone);
        setState(() {
          _accountCreated = true;
          _awaitingOtp = false;
          _step = 1;
        });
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

  void _prefillBusinessAfterAccount(String ownerName, String phone) {
    if (_bizPhoneCtrl.text.trim().isEmpty) {
      _bizPhoneCtrl.text = phone;
    }
  }

  // ── STEP 2: Tell Us About Your Business ──────────────────────────────────
  Future<void> _submitBusiness() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final bizName = _bizNameCtrl.text.trim();
    if (bizName.isEmpty) {
      setState(() => _error =
          sw ? 'Weka jina la biashara yako' : 'Enter your business name');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final address = _bizAddressCtrl.text.trim();
      final contact = _bizPhoneCtrl.text.trim();
      final tin = _bizTinCtrl.text.trim();
      final owner = _nameCtrl.text.trim().isNotEmpty
          ? _nameCtrl.text.trim()
          : store.profile.ownerName;

      await store.updateProfile(
        store.profile.copyWith(
          storeName: bizName,
          ownerName: owner,
          physicalAddress: address,
          contactNumber: contact,
          taxId: tin,
        ),
      );
      if (store.stores.isNotEmpty) {
        final active = store.stores.firstWhere(
          (s) => s.id == store.activeStoreId,
          orElse: () => store.stores.first,
        );
        await store.saveStore(
          active.copyWith(
            name: bizName,
            address: address,
            contact: contact,
          ),
        );
      }
      if (!mounted) return;
      setState(() => _step = 2);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── STEP 3: Choose Your POS Mode ─────────────────────────────────────────
  Future<void> _submitMode() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await store.updateTaxSettings(
        store.taxSettings.copyWith(
          enabled: _enableVat,
          taxLabel: store.taxSettings.taxLabel.trim().isEmpty
              ? 'VAT'
              : store.taxSettings.taxLabel,
          ratePercent: store.taxSettings.ratePercent <= 0
              ? 18.0
              : store.taxSettings.ratePercent,
        ),
      );
      final checkoutMode = switch (_mode) {
        _SquarePosMode.quickService => 'favorites',
        _SquarePosMode.retail ||
        _SquarePosMode.wholesale ||
        _SquarePosMode.standard =>
          'library',
      };
      await store.setStorePreferences(
        store.storePreferences.copyWith(
          requireOpenShiftForSales: _requireShift,
          defaultCheckoutMode: checkoutMode,
          enableAdvancedAccounting: _mode == _SquarePosMode.wholesale
              ? true
              : store.storePreferences.enableAdvancedAccounting,
        ),
      );
      if (!mounted) return;
      setState(() => _step = 3);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── STEP 4: Hardware & Readiness Actions ─────────────────────────────────
  Future<void> _addFirstItem() async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final created = await Navigator.of(context).push<InventoryProductItem>(
      MaterialPageRoute<InventoryProductItem>(
        builder: (_) => const SquareItemEditorScreen(nextCode: 'P001'),
      ),
    );
    if (created == null || !mounted) return;
    await store.addProduct(created);
    if (!mounted) return;
    setState(() => _firstItemAddedName = created.name);
    showSqToast(
      context,
      sw ? '${created.name} imeongezwa' : 'Added ${created.name}',
    );
  }

  Future<void> _pairPrinter() async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final picked = await showSquarePrinterPicker(context);
    if (picked == null || !mounted) return;
    await store.setStorePreferences(
      store.storePreferences.copyWith(
        thermalPrinterName: picked.name,
        thermalPrinterAddress: picked.address,
      ),
    );
    if (mounted) {
      showSqToast(
        context,
        sw ? 'Printa imeunganishwa' : 'Printer paired',
      );
    }
  }

  Future<void> _openCashDrawer() async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final ctrl = TextEditingController(text: '0');

    final floatAmt = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [ctrl],
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqModalHeader(
                  title: sw ? 'Anza zamu ya droo' : 'Start drawer shift',
                  actionLabel: sw ? 'Anza' : 'Start',
                  onAction: () {
                    final v = double.tryParse(
                            ctrl.text.trim().replaceAll(',', '')) ??
                        0;
                    Navigator.of(ctx).pop(v < 0 ? 0.0 : v);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: SqText.pageTitle,
                    decoration: InputDecoration(
                      labelText: sw
                          ? 'Fedha ya kuanzia kwenye droo'
                          : 'Starting cash float',
                      prefixText: '$currency ',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (floatAmt != null && mounted) {
      final reg = store.storePreferences.defaultRegisterName.trim();
      await store.startShift(
        register: reg.isNotEmpty ? reg : 'Register 1',
        openingFloat: floatAmt,
        openedBy: store.currentUser?.name ?? store.profile.ownerName,
      );
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Zamu ya droo imefunguliwa' : 'Cash drawer shift started',
        );
      }
    }
  }

  Future<void> _finishOnboarding() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<PosLocalStore>().markOnboardingComplete();
      if (mounted) widget.onFinished();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final progress = (_step + 1) / _totalSteps;
    final canSkip = _step >= 2;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Square Monochrome Step Header + animated linear progress bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  SqCircleButton(
                    icon: SqIcons.back,
                    onTap: _busy ? null : _goBack,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          sw
                              ? 'Hatua ${_step + 1} kati ya $_totalSteps'
                              : 'Step ${_step + 1} of $_totalSteps',
                          style: SqText.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            color: SqColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(SqRadius.pill),
                          child: SizedBox(
                            height: 3.5,
                            child: Stack(
                              children: [
                                Container(color: SqColors.pillFill),
                                FractionallySizedBox(
                                  widthFactor: progress,
                                  child: Container(color: SqColors.primary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  if (canSkip)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () {
                              if (_step == 2) {
                                setState(() => _step = 3);
                              } else {
                                _finishOnboarding();
                              }
                            },
                      style: TextButton.styleFrom(
                        foregroundColor: SqColors.inkMuted,
                        minimumSize: const Size(38, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: Text(
                        sw ? 'Ruka' : 'Skip',
                        style: SqText.label.copyWith(color: SqColors.inkMuted),
                      ),
                    )
                  else
                    const SizedBox(width: 38),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: SqColors.divider),

            // Active step body
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey('step_${_step}_$_awaitingOtp'),
                  child: switch (_step) {
                    0 => _buildAccountStep(sw),
                    1 => _buildBusinessStep(sw),
                    2 => _buildModeStep(sw),
                    _ => _buildRegisterSetupStep(store, sw),
                  },
                ),
              ),
            ),

            // Pinned Square CTA footer
            Container(
              decoration: BoxDecoration(
                color: SqColors.canvas,
                border: Border(top: BorderSide(color: SqColors.divider)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqPrimaryPillButton(
                    busy: _busy,
                    label: switch (_step) {
                      0 => _awaitingOtp
                          ? (sw ? 'Thibitisha na endelea' : 'Verify & continue')
                          : (sw ? 'Endelea' : 'Continue'),
                      1 => sw ? 'Endelea' : 'Continue',
                      2 => sw ? 'Endelea' : 'Continue',
                      _ => sw ? 'Anza kuuza' : 'Start selling',
                    },
                    onPressed: _busy
                        ? null
                        : switch (_step) {
                            0 => _submitAccount,
                            1 => _submitBusiness,
                            2 => _submitMode,
                            _ => _finishOnboarding,
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountStep(bool sw) {
    if (_awaitingOtp) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
        children: [
          Text(
            sw ? 'Thibitisha namba yako' : 'Verify your phone',
            style: SqText.pageTitle.copyWith(fontSize: 26),
          ),
          const SizedBox(height: 6),
          Text(
            '${sw ? 'Tarakimu 6 zimetumwa kwa' : 'Enter the 6-digit code sent to'} ${_phoneCtrl.text.trim()}',
            style: SqText.rowSubtitle.copyWith(fontSize: 14.5),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            _ErrorBanner(message: _error!),
            const SizedBox(height: 14),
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
              onPressed: _resendSeconds > 0 || _busy ? null : _submitAccount,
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

    final hasLen = _passwordCtrl.text.length >= 6;
    final matches =
        _passwordCtrl.text.isNotEmpty && _passwordCtrl.text == _confirmCtrl.text;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      children: [
        Text(
          sw ? 'Fungua akaunti yako' : 'Create your account',
          style: SqText.pageTitle.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 6),
        Text(
          sw
              ? 'Weka taarifa za mmiliki wa duka ili kuanza kupokea mauzo.'
              : 'Enter your details to start taking sales and tracking your store.',
          style: SqText.rowSubtitle.copyWith(fontSize: 14.5, height: 1.4),
        ),
        const SizedBox(height: 20),
        if (_error != null) ...[
          _ErrorBanner(message: _error!),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Jina kamili' : 'Full name',
            hintText: sw ? 'mf. Amina Hassan' : 'e.g. Jane Doe',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Namba ya simu' : 'Phone number',
            hintText: '+255 7XX XXX XXX',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('wizard-password'),
          controller: _passwordCtrl,
          obscureText: _obscurePass,
          keyboardType: TextInputType.visiblePassword,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: sw ? 'Nenosiri' : 'Password',
            suffixIcon: IconButton(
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
          keyboardType: TextInputType.visiblePassword,
          enableSuggestions: false,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: sw ? 'Thibitisha nenosiri' : 'Confirm password',
          ),
        ),
        const SizedBox(height: 14),
        _CheckRule(
          met: hasLen,
          text: sw ? 'Herufi 6 au zaidi' : 'At least 6 characters',
        ),
        const SizedBox(height: 6),
        _CheckRule(
          met: matches,
          text: sw ? 'Manenosiri yanafanana' : 'Passwords match',
        ),
        const SizedBox(height: 18),
        Text(
          sw
              ? 'Kwa kuendelea unakubali Masharti ya Matumizi na Sera ya Faragha.'
              : 'By continuing, you agree to the Terms of Service and Privacy Policy.',
          style: SqText.caption.copyWith(height: 1.4),
        ),
      ],
    );
  }

  Widget _buildBusinessStep(bool sw) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      children: [
        Text(
          sw ? 'Tuambie kuhusu biashara yako' : 'Tell us about your business',
          style: SqText.pageTitle.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 6),
        Text(
          sw
              ? 'Taarifa hizi zitaonekana kwenye risiti za wateja na ripoti zako.'
              : 'This appears on your customer receipts, statements, and sales reports.',
          style: SqText.rowSubtitle.copyWith(fontSize: 14.5, height: 1.4),
        ),
        const SizedBox(height: 20),
        if (_error != null) ...[
          _ErrorBanner(message: _error!),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: _bizNameCtrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Jina la biashara *' : 'Business name *',
            hintText: sw ? 'mf. GreenLeaf Mart' : 'e.g. GreenLeaf Mart',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bizAddressCtrl,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Anwani / Mtaa (hiari)' : 'Street address (optional)',
            hintText: sw ? 'mf. Kariakoo, Dar es Salaam' : 'e.g. Main St, City',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bizPhoneCtrl,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: sw ? 'Simu ya duka' : 'Business phone',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bizTinCtrl,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: sw ? 'Namba ya kodi / TIN (hiari)' : 'Tax ID / TIN (optional)',
          ),
        ),
      ],
    );
  }

  Widget _buildModeStep(bool sw) {
    final modes = <({
      _SquarePosMode id,
      IconData icon,
      String title,
      String subtitle,
    })>[
      (
        id: _SquarePosMode.retail,
        icon: SqIcons.items,
        title: sw ? 'Duka la Rejareja (Retail)' : 'Retail',
        subtitle: sw
            ? 'Barcode, ufuatiliaji wa stoo, na mauzo ya bidhaa nyingi.'
            : 'Barcode scanning, stock tracking, and quick item lookup.',
      ),
      (
        id: _SquarePosMode.quickService,
        icon: Icons.local_cafe_outlined,
        title: sw ? 'Huduma ya Haraka / Chakula' : 'Quick Service',
        subtitle: sw
            ? 'Vigae vya haraka, vikapu vilivyohifadhiwa na malipo ya papo hapo.'
            : 'Fast counter checkout, favorites grid, and saved baskets.',
      ),
      (
        id: _SquarePosMode.standard,
        icon: SqIcons.checkout,
        title: sw ? 'Kawaida (Standard POS)' : 'Standard POS',
        subtitle: sw
            ? 'Kikokotoo cha kiasi maalum na katalogi rahisi kwa biashara yoyote.'
            : 'Classic keypad custom amounts and simple catalog for any seller.',
      ),
      (
        id: _SquarePosMode.wholesale,
        icon: SqIcons.customers,
        title: sw ? 'Jumla na Mikopo' : 'Wholesale & Credit',
        subtitle: sw
            ? 'Vipimo vya jumla, daftari la madeni ya wateja na uhasibu wa kina.'
            : 'Bulk units, customer credit ledgers, suppliers, and accounting.',
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        Text(
          sw ? 'Chagua aina ya biashara' : 'Choose your POS mode',
          style: SqText.pageTitle.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 6),
        Text(
          sw
              ? 'Unaweza kubadili mipangilio hii wakati wowote.'
              : 'You can adjust these settings anytime.',
          style: SqText.rowSubtitle.copyWith(fontSize: 14.5, height: 1.4),
        ),
        const SizedBox(height: 18),
        for (final m in modes) ...[
          _ModeSelectCard(
            icon: m.icon,
            title: m.title,
            subtitle: m.subtitle,
            selected: _mode == m.id,
            onTap: () => setState(() => _mode = m.id),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        Divider(height: 1, thickness: 1, color: SqColors.divider),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            sw ? 'Washa kodi ya mauzo (VAT 18%)' : 'Enable sales tax (18% VAT)',
            style: SqText.rowTitle,
          ),
          subtitle: Text(
            sw
                ? 'Unaweza kubadilisha kiwango kwenye Mipangilio'
                : 'You can customize the rate in Settings',
            style: SqText.rowSubtitle,
          ),
          value: _enableVat,
          onChanged: (v) => setState(() => _enableVat = v),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(
            sw
                ? 'Hitaji zamu ya droo kabla ya kuuza'
                : 'Require open cash drawer shift',
            style: SqText.rowTitle,
          ),
          subtitle: Text(
            sw
                ? 'Hufuatilia fedha ya kuanzia na kufunga kila siku'
                : 'Tracks starting float and daily cash-up variance',
            style: SqText.rowSubtitle,
          ),
          value: _requireShift,
          onChanged: (v) => setState(() => _requireShift = v),
        ),
      ],
    );
  }

  Widget _buildRegisterSetupStep(PosLocalStore store, bool sw) {
    final hasItems = store.inventory.isNotEmpty;
    final hasPrinter =
        store.storePreferences.thermalPrinterAddress.trim().isNotEmpty;
    final hasShift = store.openShift != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        Text(
          sw ? 'Andaa kasha lako' : 'Set up your register',
          style: SqText.pageTitle.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 6),
        Text(
          sw
              ? 'Ongeza bidhaa ya kwanza au unganisha printa — au anza kuuza mara moja.'
              : 'Add your first item or printer now, or start selling right away.',
          style: SqText.rowSubtitle.copyWith(fontSize: 14.5, height: 1.4),
        ),
        const SizedBox(height: 20),
        _SetupActionCard(
          icon: SqIcons.items,
          title: sw ? 'Ongeza bidhaa ya kwanza' : 'Add your first item',
          subtitle: hasItems
              ? (_firstItemAddedName != null
                  ? '${sw ? 'Imeongezwa' : 'Added'}: $_firstItemAddedName'
                  : '${store.inventory.length} ${sw ? 'bidhaa kwenye stoo' : 'item(s) in library'}')
              : (sw
                  ? 'Weka jina, bei, na idadi ya stoo'
                  : 'Create an item with price, barcode, and stock'),
          completed: hasItems,
          onTap: _addFirstItem,
        ),
        const SizedBox(height: 10),
        _SetupActionCard(
          icon: SqIcons.print,
          title: sw ? 'Unganisha printa ya risiti' : 'Connect receipt printer',
          subtitle: hasPrinter
              ? (store.storePreferences.thermalPrinterName.isNotEmpty
                  ? store.storePreferences.thermalPrinterName
                  : store.storePreferences.thermalPrinterAddress)
              : (sw
                  ? 'Printa ya Bluetooth ya 58mm au 80mm'
                  : 'Pair a 58mm or 80mm Bluetooth thermal printer'),
          completed: hasPrinter,
          onTap: _pairPrinter,
        ),
        const SizedBox(height: 10),
        _SetupActionCard(
          icon: SqIcons.register,
          title: sw ? 'Fungua droo ya fedha' : 'Open cash drawer shift',
          subtitle: hasShift
              ? (sw ? 'Zamu iko wazi tayari' : 'Shift is open and ready')
              : (sw
                  ? 'Weka fedha ya kuanzia ya leo'
                  : 'Record today\'s starting cash float'),
          completed: hasShift,
          onTap: hasShift ? null : _openCashDrawer,
        ),
      ],
    );
  }
}

class _ModeSelectCard extends StatelessWidget {
  const _ModeSelectCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SqColors.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SqRadius.lg),
        side: BorderSide(
          color: selected ? SqColors.primary : SqColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? SqColors.primary : SqColors.controlFill,
                  borderRadius: BorderRadius.circular(SqRadius.md),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 20,
                  color: selected ? SqColors.onPrimary : SqColors.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SqText.rowTitle.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: SqText.rowSubtitle.copyWith(height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: selected ? SqColors.primary : SqColors.borderStrong,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupActionCard extends StatelessWidget {
  const _SetupActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.completed,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool completed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SqColors.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SqRadius.lg),
        side: BorderSide(
          color: completed ? SqColors.positiveFg : SqColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      completed ? SqColors.positiveBg : SqColors.controlFill,
                  borderRadius: BorderRadius.circular(SqRadius.md),
                ),
                alignment: Alignment.center,
                child: Icon(
                  completed ? SqIcons.check : icon,
                  size: 20,
                  color: completed ? SqColors.positiveFg : SqColors.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: SqText.rowTitle
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: SqText.rowSubtitle,
                    ),
                  ],
                ),
              ),
              if (!completed)
                Icon(
                  SqIcons.chevronRight,
                  size: 20,
                  color: SqColors.chevron,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckRule extends StatelessWidget {
  const _CheckRule({required this.met, required this.text});

  final bool met;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          met ? SqIcons.check : Icons.circle_outlined,
          size: 15,
          color: met ? SqColors.positiveFg : SqColors.inkTertiary,
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: SqText.caption.copyWith(
            color: met ? SqColors.ink : SqColors.inkMuted,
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
