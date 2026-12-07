import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/widgets/capability_provider.dart';
import '../shell/square_app_shell.dart';
import 'square_auth_flows.dart';
import 'square_login_screen.dart';
import 'square_onboarding_wizard.dart';

/// Root Square Auth, Onboarding & Shell router.
/// Routes cold starts into the full authentic Square POS Mobile onboarding:
/// Welcome -> 4-Step Setup Wizard (Account -> Business -> Mode -> Register) -> AppShell.
class SquareAuthGate extends StatefulWidget {
  const SquareAuthGate({super.key});

  @override
  State<SquareAuthGate> createState() => _SquareAuthGateState();
}

enum _SqAuthStep { welcome, login, onboardingWizard, reset }

class _SquareAuthGateState extends State<SquareAuthGate> {
  _SqAuthStep _step = _SqAuthStep.welcome;
  bool _inSetupWizard = false;
  bool _manualWelcome = false;
  bool _wasLoggedIn = false;

  @override
  Widget build(BuildContext context) {
    final auth = context.select<
        PosLocalStore,
        ({
          bool isLoggedIn,
          bool hasCompletedOnboarding,
          String languageCode,
        })>(
      (s) => (
        isLoggedIn: s.isLoggedIn,
        hasCompletedOnboarding: s.hasCompletedOnboarding,
        languageCode: s.languageCode,
      ),
    );
    final store = context.read<PosLocalStore>();

    if (_wasLoggedIn && !auth.isLoggedIn) {
      _inSetupWizard = false;
      _manualWelcome = false;
      _step = _SqAuthStep.login;
    }
    _wasLoggedIn = auth.isLoggedIn;

    // Keep the user inside the 4-step Square Onboarding Wizard even after
    // Step 1 creates and signs in their owner account, until Step 4 finishes.
    if (_inSetupWizard) {
      return SquareOnboardingWizard(
        onFinished: () {
          setState(() {
            _inSetupWizard = false;
            _manualWelcome = false;
          });
        },
        onBackToWelcome: () {
          setState(() {
            _inSetupWizard = false;
            _manualWelcome = true;
            _step = _SqAuthStep.welcome;
          });
        },
      );
    }

    if (!auth.isLoggedIn) {
      final showWelcome = _manualWelcome ||
          (!auth.hasCompletedOnboarding && _step == _SqAuthStep.welcome);

      if (showWelcome) {
        return SquareWelcomeScreen(
          onCreateAccount: () {
            setState(() {
              _manualWelcome = false;
              _inSetupWizard = true;
              _step = _SqAuthStep.onboardingWizard;
            });
          },
          onSignIn: () {
            setState(() {
              _manualWelcome = false;
              _step = _SqAuthStep.login;
            });
          },
        );
      }

      if (_step == _SqAuthStep.reset) {
        return SquareResetPasswordScreen(
          onBackToSignIn: () => setState(() => _step = _SqAuthStep.login),
        );
      }

      return SquareLoginScreen(
        onCreateAccount: () {
          setState(() {
            _manualWelcome = false;
            _inSetupWizard = true;
            _step = _SqAuthStep.onboardingWizard;
          });
        },
        onForgotPassword: () => setState(() => _step = _SqAuthStep.reset),
        onBackToWelcome: () {
          setState(() {
            _manualWelcome = true;
            _step = _SqAuthStep.welcome;
          });
        },
      );
    }

    return CapabilityProvider(
      capabilities: store.activeCapabilities,
      child: const SquareAppShell(),
    );
  }
}
