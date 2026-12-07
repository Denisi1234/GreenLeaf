import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/app_update_service.dart';
import '../../service/pos_local_store.dart';
import '../checkout/square_checkout_screen.dart';
import '../core/square_core.dart';
import '../items/square_items_screen.dart';
import '../more/square_more_screen.dart';
import '../reports/square_reports_screen.dart';
import '../transactions/square_transactions_screen.dart';
import 'square_bottom_nav.dart';

/// Keeps each workspace tab mounted when navigation changes.
class SquareAppShell extends StatefulWidget {
  const SquareAppShell({
    super.key,
    this.initialTab = SquareTab.checkout,
  });

  final SquareTab initialTab;

  @override
  State<SquareAppShell> createState() => _SquareAppShellState();
}

class _SquareAppShellState extends State<SquareAppShell> {
  late SquareTab _tab;

  late final List<Widget> _pages = [
    SquareCheckoutScreen(
      onOpenItems: () => _select(SquareTab.items),
    ),
    const SquareTransactionsScreen(),
    const SquareItemsScreen(),
    const SquareReportsScreen(),
    const SquareMoreScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  void _select(SquareTab next) {
    if (next == _tab) return;
    setState(() => _tab = next);
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');
    final useSidebar = MediaQuery.sizeOf(context).width >= 1024;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: ValueListenableBuilder<bool>(
        valueListenable: AppUpdateService.instance.updateDownloaded,
        builder: (context, ready, _) {
          final workspace = Row(
            children: [
              if (useSidebar)
                SquareBottomNav(
                  currentTab: _tab,
                  onChanged: _select,
                  sidebar: true,
                ),
              Expanded(
                key: const ValueKey('pos-workspace'),
                child: IndexedStack(
                  index: _tab.index,
                  children: _pages,
                ),
              ),
            ],
          );
          return Column(
            children: [
              if (ready)
                SafeArea(
                  bottom: false,
                  child: Container(
                    width: double.infinity,
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: SqSpace.lg),
                    decoration: BoxDecoration(
                      color: SqColors.surfaceSubtle,
                      border:
                          Border(bottom: BorderSide(color: SqColors.divider)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.system_update_rounded,
                            size: 16, color: SqColors.ink),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sw
                                ? 'Toleo jipya liko tayari'
                                : 'Update ready',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SqText.rowSubtitle.copyWith(
                              color: SqColors.ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: AppUpdateService.instance.completeUpdate,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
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
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: ready
                    ? MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        child: workspace,
                      )
                    : workspace,
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: useSidebar
          ? null
          : SquareBottomNav(currentTab: _tab, onChanged: _select),
    );
  }
}
