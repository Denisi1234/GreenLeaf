import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';

class SquareWelcomeScreen extends StatelessWidget {
  const SquareWelcomeScreen({
    super.key,
    required this.onCreateAccount,
    required this.onSignIn,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>(
      (s) => s.languageCode == 'sw',
    );
    final photo = Image.asset(
      'assets/images/onboarding/onboarding_checkout.jpg',
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.24),
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => ColoredBox(color: SqColors.surfaceSubtle),
    );
    final actions = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            sw ? 'Fungua rejista yako' : 'Open your register',
            style: SqText.pageTitle.copyWith(fontSize: 32, height: 1.1),
          ),
          const SizedBox(height: 24),
          SqPrimaryPillButton(
            label: sw ? 'Ingia' : 'Sign in',
            onPressed: onSignIn,
          ),
          const SizedBox(height: 10),
          SqSecondaryPillButton(
            label: sw ? 'Fungua akaunti' : 'Create account',
            onPressed: onCreateAccount,
          ),
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/app_logo.png',
                    width: 32,
                    height: 32,
                  ),
                  const SizedBox(width: 8),
                  Text('Aza POS', style: SqText.modalTitle),
                  const Spacer(),
                  TextButton.icon(
                    icon: const Icon(Icons.language_outlined, size: 18),
                    label: Text(sw ? 'English' : 'Kiswahili'),
                    onPressed: () => context
                        .read<PosLocalStore>()
                        .setLanguageCode(sw ? 'en' : 'sw'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final controls = SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: actions),
                  );
                  if (box.maxWidth >= 760) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: photo),
                        Expanded(child: Center(child: controls)),
                      ],
                    );
                  }
                  if (box.maxHeight < 400) return Center(child: controls);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: photo),
                      controls,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
