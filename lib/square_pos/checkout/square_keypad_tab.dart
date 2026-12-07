import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// Authentic Square POS Mobile Keypad tab:
/// - Left-aligned 44px bold tabular amount readout
/// - Framed 44px outlined "+ Note" action button (8px radius, 1px hairline border)
/// - Framed 3x4 hairline calculator card (1-9, C, 0, Square-blue +)
class SquareKeypadTab extends StatelessWidget {
  const SquareKeypadTab({
    super.key,
    required this.digits,
    required this.currency,
    required this.note,
    required this.isSwahili,
    required this.onDigit,
    required this.onClear,
    required this.onAddAmount,
    required this.onEditNote,
    this.onBackspace,
  });

  final String digits;
  final String? currency;
  final String note;
  final bool isSwahili;
  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onAddAmount;
  final VoidCallback onEditNote;
  final VoidCallback? onBackspace;

  double get _amount => double.tryParse(digits) ?? 0;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final hasAmount = _amount > 0;
    final hasNote = note.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left-aligned bold Square amount display + backspace trigger
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatMoney(_amount, currency),
                    maxLines: 1,
                    style: SqText.displayAmount.copyWith(
                      color: hasAmount ? SqColors.ink : SqColors.disabledInk,
                    ),
                  ),
                ),
              ),
              if (onBackspace != null) ...[
                const SizedBox(width: 8),
                Visibility(
                  visible: hasAmount,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: SqCircleButton(
                    icon: Icons.backspace_outlined,
                    size: 38,
                    iconSize: 18,
                    tooltip: isSwahili ? 'Futa tarakimu' : 'Backspace',
                    onTap: hasAmount ? onBackspace : null,
                  ),
                ),
              ],
            ],
          ),
        ),

        // Authentic Square bordered "+ Note" rectangular button
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SqOutlinedActionButton(
            height: 44,
            rectangular: true,
            icon: hasNote ? SqIcons.note : SqIcons.add,
            label: hasNote ? note.trim() : (isSwahili ? 'Maelezo' : 'Note'),
            fillColor: SqColors.canvas,
            textColor: hasNote ? SqColors.ink : SqColors.inkSecondary,
            onPressed: onEditNote,
          ),
        ),

        // Framed 3x4 Square hairline keypad card
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Container(
              decoration: BoxDecoration(
                color: SqColors.canvas,
                borderRadius: BorderRadius.circular(SqRadius.lg),
                border: Border.all(color: SqColors.border, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _SqPadRow(keys: [
                    _SqKey(label: '1', onTap: () => onDigit('1')),
                    _SqKey(label: '2', onTap: () => onDigit('2')),
                    _SqKey(label: '3', onTap: () => onDigit('3')),
                  ]),
                  Divider(height: 1, thickness: 1, color: SqColors.hairline),
                  _SqPadRow(keys: [
                    _SqKey(label: '4', onTap: () => onDigit('4')),
                    _SqKey(label: '5', onTap: () => onDigit('5')),
                    _SqKey(label: '6', onTap: () => onDigit('6')),
                  ]),
                  Divider(height: 1, thickness: 1, color: SqColors.hairline),
                  _SqPadRow(keys: [
                    _SqKey(label: '7', onTap: () => onDigit('7')),
                    _SqKey(label: '8', onTap: () => onDigit('8')),
                    _SqKey(label: '9', onTap: () => onDigit('9')),
                  ]),
                  Divider(height: 1, thickness: 1, color: SqColors.hairline),
                  _SqPadRow(keys: [
                    _SqKey(
                      label: 'C',
                      color: hasAmount || hasNote
                          ? SqColors.ink
                          : SqColors.inkMuted,
                      fontWeight: FontWeight.w600,
                      onTap: hasAmount || hasNote ? onClear : null,
                    ),
                    _SqKey(
                      label: '0',
                      onTap: () => onDigit('0'),
                      onLongPress: hasAmount ? () => onDigit('00') : null,
                    ),
                    _SqKey(
                      label: '+',
                      color: hasAmount
                          ? SqColors.accentBlue
                          : SqColors.disabledInk,
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      onTap: hasAmount ? onAddAmount : null,
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SqPadRow extends StatelessWidget {
  const _SqPadRow({required this.keys});

  final List<_SqKey> keys;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < keys.length; i++) ...[
            if (i > 0)
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: SqColors.hairline,
              ),
            Expanded(child: keys[i]),
          ],
        ],
      ),
    );
  }
}

class _SqKey extends StatelessWidget {
  const _SqKey({
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.color,
    this.fontWeight,
    this.fontSize,
  });

  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final FontWeight? fontWeight;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SqColors.canvas,
      child: InkWell(
        splashColor: SqColors.active.splash,
        highlightColor: SqColors.controlFill,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        onLongPress: onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onLongPress!();
              },
        child: Center(
          child: Text(
            label,
            style: SqText.keypadDigit.copyWith(
              fontSize: fontSize ?? 26,
              color: color ?? SqColors.ink,
              fontWeight: fontWeight ?? FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
