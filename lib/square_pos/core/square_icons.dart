import 'package:flutter/material.dart';

import 'square_motion.dart';
import 'square_tokens.dart';

/// Dedicated Square POS Mobile icon registry matching real Square POS
/// monochrome thin-stroke iconography.
class SqIcons {
  SqIcons._();

  // Bottom Navigation (exact Square POS Mobile icons)
  static const IconData checkout = Icons.grid_view_outlined;
  static const IconData checkoutActive = Icons.grid_view_rounded;
  static const IconData transactions = Icons.swap_horiz_rounded;
  static const IconData transactionsActive = Icons.swap_horiz_rounded;
  static const IconData items = Icons.local_offer_outlined;
  static const IconData itemsActive = Icons.local_offer_rounded;
  static const IconData reports = Icons.bar_chart_outlined;
  static const IconData reportsActive = Icons.bar_chart_rounded;
  static const IconData more = Icons.menu_rounded;
  static const IconData moreActive = Icons.menu_rounded;

  // Header & Navigation Chrome
  static const IconData close = Icons.close_rounded;
  static const IconData back = Icons.arrow_back_rounded;
  static const IconData chevronRight = Icons.chevron_right_rounded;
  static const IconData chevronDown = Icons.keyboard_arrow_down_rounded;
  static const IconData chevronUp = Icons.keyboard_arrow_up_rounded;
  static const IconData overflow = Icons.more_horiz_rounded;
  static const IconData add = Icons.add_rounded;
  static const IconData remove = Icons.remove_rounded;
  static const IconData search = Icons.search_rounded;
  static const IconData barcode = Icons.qr_code_scanner_rounded;
  static const IconData filter = Icons.tune_rounded;
  static const IconData sort = Icons.swap_vert_rounded;
  static const IconData calendar = Icons.calendar_today_outlined;

  // Checkout, Payments & Receipts
  static const IconData cash = Icons.payments_outlined;
  static const IconData card = Icons.credit_card_outlined;
  static const IconData mobileMoney = Icons.smartphone_rounded;
  static const IconData credit = Icons.person_outline_rounded;
  static const IconData split = Icons.call_split_rounded;
  static const IconData discount = Icons.percent_rounded;
  static const IconData note = Icons.edit_note_rounded;
  static const IconData ticket = Icons.receipt_long_outlined;
  static const IconData hold = Icons.bookmark_border_rounded;
  static const IconData print = Icons.print_outlined;
  static const IconData share = Icons.ios_share_rounded;
  static const IconData refund = Icons.undo_rounded;

  // Back Office & More
  static const IconData customers = Icons.people_outline_rounded;
  static const IconData suppliers = Icons.local_shipping_outlined;
  static const IconData expenses = Icons.account_balance_wallet_outlined;
  static const IconData accounting = Icons.account_balance_outlined;
  static const IconData staff = Icons.badge_outlined;
  static const IconData register = Icons.point_of_sale_outlined;
  static const IconData settings = Icons.settings_outlined;
  static const IconData support = Icons.help_outline_rounded;
  static const IconData signOut = Icons.logout_rounded;
  static const IconData delete = Icons.delete_outline_rounded;
  static const IconData check = Icons.check_rounded;
  static const IconData store = Icons.local_mall_outlined;
  static const IconData onlineStore = Icons.public_rounded;
  static const IconData lock = Icons.lock_outline_rounded;
  static const IconData sync = Icons.sync_rounded;
}

/// Square's signature post-sale thin-stroke circular checkmark (60px, 1.8px stroke)
/// with smooth stroke-drawing micro-interaction.
class SqCheckmarkCircle extends StatelessWidget {
  const SqCheckmarkCircle({
    super.key,
    this.size = 60,
    this.color,
    this.animate = true,
  });

  final double size;
  final Color? color;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return SqAnimatedCheckmark(
      size: size,
      color: color ?? SqColors.ink,
      animate: animate,
    );
  }
}
