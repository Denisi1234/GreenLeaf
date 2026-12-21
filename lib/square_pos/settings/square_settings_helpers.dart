import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';

/// Trailing subtitle text used on settings rows.
Widget squareSettingValue(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: SqText.rowSubtitle,
    );

/// Clean bottom-sheet Business Type picker reusable from Business Profile,
/// matching pure Square monochrome hairline rows.
Future<BusinessTypePreset?> showBusinessTypePickerSheet(
  BuildContext context, {
  required String selectedId,
}) {
  final sw = context.read<PosLocalStore>().languageCode == 'sw';
  return showModalBottomSheet<BusinessTypePreset>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SqColors.surface,
    builder: (sheetCtx) => SizedBox(
      height: MediaQuery.sizeOf(sheetCtx).height * 0.78,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SqModalHeader(
              title: sw ? 'Aina ya biashara' : 'Business type',
              subtitle: sw
                  ? 'Hurekebisha makundi na vipimo vya bidhaa'
                  : 'Tailors categories and default item units',
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 20),
                itemCount: BusinessTypeCatalog.all.length,
                itemBuilder: (_, idx) {
                  final preset = BusinessTypeCatalog.all[idx];
                  final active = preset.id == selectedId;
                  return SqRow(
                    minHeight: 60,
                    leading: Icon(preset.icon, size: 20, color: SqColors.ink),
                    title: preset.label(sw),
                    subtitle: preset.subtitle(sw),
                    trailing: active
                        ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                        : null,
                    showDivider: idx < BusinessTypeCatalog.all.length - 1,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(sheetCtx).pop(preset);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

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
