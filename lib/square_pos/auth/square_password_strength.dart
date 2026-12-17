import 'package:flutter/material.dart';

import '../core/square_core.dart';

/// Clean Square-monochrome live password strength bar & checklist shared across
/// Create Store, Register, Reset Password, and Change Password screens.
class SqPasswordStrengthIndicator extends StatelessWidget {
  const SqPasswordStrengthIndicator({
    super.key,
    required this.password,
    required this.isSwahili,
    this.confirmPassword,
  });

  final String password;
  final bool isSwahili;
  final String? confirmPassword;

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
    final showConfirm = confirmPassword != null;
    final matches = password.isNotEmpty && password == confirmPassword;

    final Color barColor = switch (score) {
      1 => SqColors.negativeFg,
      2 => SqColors.warningFg,
      3 => SqColors.positiveFg,
      _ => SqColors.border,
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
                      color: i <= score ? barColor : SqColors.pillFill,
                      borderRadius: BorderRadius.circular(SqRadius.pill),
                    ),
                  ),
                ),
                if (i < 3) const SizedBox(width: 6),
              ],
              const SizedBox(width: 10),
              Text(
                strengthLabel,
                style: SqText.caption.copyWith(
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
        if (showConfirm) ...[
          const SizedBox(height: 6),
          _PasswordRuleRow(
            met: matches,
            label: sw ? 'Manenosiri yanafanana' : 'Passwords match',
          ),
        ],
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
          met ? SqIcons.check : Icons.circle_outlined,
          size: 16,
          color: met ? SqColors.positiveFg : SqColors.inkTertiary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: SqText.rowSubtitle.copyWith(
              color: met ? SqColors.ink : SqColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
