import 'package:flutter/widgets.dart';

import '../../square_pos/checkout/square_checkout_screen.dart';

/// Existing sales entry points use the same register as the main navigation.
class SalesPage extends SquareCheckoutScreen {
  const SalesPage({
    super.key,
    bool useSharedShell = false,
    VoidCallback? onOpenInventory,
  }) : super(onOpenItems: onOpenInventory);
}

typedef SalesDashboardView = SalesPage;
