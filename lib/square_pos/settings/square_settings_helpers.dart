import 'package:flutter/material.dart';

import '../core/square_core.dart';

/// Trailing subtitle text used on settings rows.
Widget squareSettingValue(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: SqText.rowSubtitle,
    );

/// Shared single-select bottom sheet used across settings sub-screens.
Future<void> showSquareOptionPicker(
  BuildContext context, {
  required String title,
  required List<({String id, String label})> options,
  required String current,
  required Future<void> Function(String) onPicked,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: SqColors.surface,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SqModalHeader(title: title),
          for (var i = 0; i < options.length; i++)
            SqRow(
              title: options[i].label,
              showDivider: i < options.length - 1,
              trailing: current == options[i].id
                  ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                  : null,
              onTap: () async {
                await onPicked(options[i].id);
                if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
