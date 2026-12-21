import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../core/square_core.dart';

/// Collects keyboard/HID scanner input when the device camera is unavailable.
class SquareBarcodeSheet extends StatefulWidget {
  const SquareBarcodeSheet({super.key});

  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (_) => const SquareBarcodeSheet(),
    );
  }

  @override
  State<SquareBarcodeSheet> createState() => _SquareBarcodeSheetState();
}

class _SquareBarcodeSheetState extends State<SquareBarcodeSheet> {
  String _code = '';

  void _submit(String input) {
    final code = input.trim();
    if (code.isNotEmpty) Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: AppStrings.of(context).text('Scan or enter barcode'),
                actionLabel: AppStrings.of(context).text('Confirm'),
                onAction: _code.isEmpty ? null : () => _submit(_code),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  autofocus: true,
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: AppStrings.of(context).text('Barcode / SKU'),
                    prefixIcon: Icon(SqIcons.barcode, color: SqColors.inkMuted),
                  ),
                  onChanged: (value) => setState(() => _code = value.trim()),
                  onSubmitted: _submit,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
