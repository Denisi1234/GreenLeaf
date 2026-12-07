import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';

/// Brand-new 100% Square POS Mobile Change Password screen.
class SquareChangePasswordScreen extends StatefulWidget {
  const SquareChangePasswordScreen({super.key});

  @override
  State<SquareChangePasswordScreen> createState() =>
      _SquareChangePasswordScreenState();
}

class _SquareChangePasswordScreenState
    extends State<SquareChangePasswordScreen> {
  final TextEditingController _currentCtrl = TextEditingController();
  final TextEditingController _nextCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _obscureConfirm = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _nextCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final current = _currentCtrl.text;
    final next = _nextCtrl.text;
    final confirm = _confirmCtrl.text;

    if (current.isEmpty) {
      setState(() => _error =
          sw ? 'Weka nenosiri la sasa' : 'Enter your current password');
      return;
    }
    if (next.length < 6) {
      setState(() => _error = sw
          ? 'Nenosiri jipya liwe na herufi 6 au zaidi'
          : 'New password must be at least 6 characters');
      return;
    }
    if (next == current) {
      setState(() => _error = sw
          ? 'Chagua nenosiri jipya tofauti na la sasa'
          : 'Choose a password different from your current one');
      return;
    }
    if (next != confirm) {
      setState(() => _error =
          sw ? 'Manenosiri mapya hayafanani' : 'New passwords do not match');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final ok = await store.changeCurrentUserPassword(
        currentPassword: current,
        newPassword: next,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _error = switch (store.lastAuthError) {
            'current_password_incorrect' => sw
                ? 'Nenosiri la sasa si sahihi'
                : 'Current password is incorrect',
            'password_too_short' => sw
                ? 'Nenosiri liwe na herufi 6 au zaidi'
                : 'Password must be at least 6 characters',
            'user_not_found' => sw
                ? 'Hakuna akaunti ya ndani kwa kikao hiki'
                : 'No local account found for this session',
            _ => sw
                ? 'Imeshindikana kubadilisha nenosiri'
                : 'Could not update password',
          };
        });
        return;
      }
      showSqToast(
        context,
        sw ? 'Nenosiri limebadilishwa' : 'Password updated',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');
    final nextLen = _nextCtrl.text.length;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Badili nenosiri' : 'Change password',
            useBack: true,
            actionLabel: _saving
                ? (sw ? 'Inahifadhi…' : 'Saving…')
                : (sw ? 'Hifadhi' : 'Save'),
            onAction: _saving ? null : _submit,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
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
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                TextField(
                  controller: _currentCtrl,
                  obscureText: _obscureCurrent,
                  keyboardType: TextInputType.visiblePassword,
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
                        size: 20,
                        color: SqColors.inkSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nextCtrl,
                  obscureText: _obscureNext,
                  keyboardType: TextInputType.visiblePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: sw ? 'Nenosiri jipya' : 'New password',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureNext = !_obscureNext),
                      icon: Icon(
                        _obscureNext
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
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  keyboardType: TextInputType.visiblePassword,
                  enableSuggestions: false,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText:
                        sw ? 'Thibitisha nenosiri jipya' : 'Confirm password',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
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
                const SizedBox(height: 16),
                _RuleRow(
                  met: nextLen >= 6,
                  label: sw ? 'Herufi 6 au zaidi' : 'At least 6 characters',
                ),
                const SizedBox(height: 6),
                _RuleRow(
                  met: _nextCtrl.text.isNotEmpty &&
                      _nextCtrl.text == _confirmCtrl.text,
                  label: sw ? 'Manenosiri yanafanana' : 'Passwords match',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.met, required this.label});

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
        Text(
          label,
          style: SqText.rowSubtitle.copyWith(
            color: met ? SqColors.ink : SqColors.inkSecondary,
          ),
        ),
      ],
    );
  }
}
