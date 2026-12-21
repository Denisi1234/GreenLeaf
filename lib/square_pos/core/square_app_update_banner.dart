import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/app_update_service.dart';
import '../../service/pos_local_store.dart';
import 'square_tokens.dart';

/// Shared update-ready bar displayed cleanly above the active POS workspace.
class SqAppUpdateBanner extends StatelessWidget {
  const SqAppUpdateBanner({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');
    if (!enabled) return child;
    return ValueListenableBuilder<bool>(
      valueListenable: AppUpdateService.instance.updateDownloaded,
      builder: (context, ready, _) {
        if (!ready) return child;
        return Column(
          children: [
            SafeArea(
              bottom: false,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: SqSpace.lg,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: SqColors.surfaceSubtle,
                  border: Border(bottom: BorderSide(color: SqColors.divider)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.system_update_rounded,
                      size: 18,
                      color: SqColors.ink,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sw ? 'Toleo jipya liko tayari' : 'Update ready',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SqText.rowSubtitle.copyWith(
                          color: SqColors.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: AppUpdateService.instance.completeUpdate,
                      borderRadius: BorderRadius.circular(SqRadius.sm),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 36),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Text(
                            sw ? 'Anzisha upya' : 'Restart',
                            style: SqText.label.copyWith(
                              color: SqColors.ink,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}
