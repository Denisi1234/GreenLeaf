import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../service/marketplace_merchant_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/widgets/app_image.dart';
import '../auth/square_setup_guide_sheet.dart';
import '../core/square_core.dart';
import '../customers/square_customers_screen.dart';
import '../settings/square_business_profile_screen.dart';
import '../settings/square_settings_screen.dart';
import '../shell/square_quick_switch_sheet.dart';
import 'square_accounting_screen.dart';
import 'square_cash_drawer_screen.dart';
import 'square_expenses_screen.dart';
import 'square_online_store_screen.dart';
import 'square_suppliers_screen.dart';
import 'square_team_screen.dart';

class SquareMoreScreen extends StatefulWidget {
  const SquareMoreScreen({super.key, this.onLaunchUrl});

  /// Optional external URL launcher override for tests.
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  @override
  State<SquareMoreScreen> createState() => _SquareMoreScreenState();
}

class _SquareMoreScreenState extends State<SquareMoreScreen> {
  static const String _playStorePackageId = 'com.azapos.app';

  bool _signingOut = false;

  Future<bool> _tryLaunchUri(Uri uri) async {
    final launcher = widget.onLaunchUrl;
    if (launcher != null) return launcher(uri);
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<void> _openPlayStoreRating(bool sw) async {
    final uris = <Uri>[
      Uri.parse('market://details?id=$_playStorePackageId'),
      Uri.parse(
        'https://play.google.com/store/apps/details?id=$_playStorePackageId',
      ),
    ];
    for (final uri in uris) {
      if (await _tryLaunchUri(uri)) return;
    }
    if (!mounted) return;
    showSqToast(
      context,
      sw
          ? 'Imeshindikana kufungua Play Store'
          : 'Unable to open Google Play Store',
      isError: true,
    );
  }

  Future<void> _confirmSignOut(bool sw) async {
    if (_signingOut) return;
    final ok = await showSqConfirmSheet(
      context,
      title: sw ? 'Ondoka kwenye akaunti' : 'Sign out',
      message: sw
          ? 'Una uhakika unataka kutoka kwenye akaunti hii?'
          : 'Are you sure you want to sign out of this device?',
      cancelLabel: sw ? 'Ghairi' : 'Cancel',
      confirmLabel: sw ? 'Ondoka' : 'Sign out',
    );
    if (!ok || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await context.read<PosLocalStore>().logout();
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final rawName = store.profile.storeName.trim().isNotEmpty
        ? store.profile.storeName.trim()
        : store.activeStoreName.trim();
    final storeName =
        rawName.isNotEmpty ? rawName : (sw ? 'Duka Langu' : 'My Store');
    final openShift = store.openShift;
    final currentRole = store.currentUser == null
        ? null
        : store.staffRoleById(store.currentUser!.roleId);
    final isCurrentAdmin = (currentRole?.isOwnerAdmin ?? false) ||
        store.hasPermission('System Settings');
    final showAccounting = store.storePreferences.enableAdvancedAccounting &&
        store.hasPermission('View Reports');
    final canManagePayments = store.hasPermission('Manage Payments');
    final canManageSettings = store.hasPermission('System Settings');
    final debtorCount = canManagePayments ? store.debtorCount : 0;
    final setupDone = SquareSetupGuideSheet.completedCount(store);
    const setupTotal = SquareSetupGuideSheet.totalMilestones;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(title: sw ? 'Zaidi' : 'More'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // 1. Store Identity + Live Shift Pill Header
                SqRow(
                  minHeight: 72,
                  showChevron: canManageSettings,
                  leading: store.profile.logoPath?.trim().isNotEmpty == true
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(SqRadius.md),
                          child: Image(
                            image: appImageProvider(
                                context, store.profile.logoPath!),
                            width: 44,
                            height: 44,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => SqMonogram(
                              name: storeName,
                              size: 44,
                              colored: true,
                            ),
                          ),
                        )
                      : Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: SqColors.primary,
                            borderRadius: BorderRadius.circular(SqRadius.md),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            SqColors.monogramFor(storeName),
                            style: SqText.rowAmount.copyWith(
                              color: SqColors.onPrimary,
                            ),
                          ),
                        ),
                  title: storeName,
                  subtitle: [
                    store.businessPreset.label(sw),
                    if (store.currentUser?.name.isNotEmpty == true)
                      store.currentUser!.name,
                  ].join(' · '),
                  onTap: canManageSettings
                      ? () => _push(const SquareBusinessProfileScreen())
                      : null,
                ),

                // Connected Online Store & Availability Row (clean monochrome style)
                AnimatedBuilder(
                  animation: MarketplaceMerchantService.instance,
                  builder: (context, _) {
                    final avail = store.storeAvailabilityStatus;
                    final online = store.storePreferences.marketplaceEnabled;
                    final pending =
                        MarketplaceMerchantService.instance.pendingCount;
                    final statusSummary = !online
                        ? (sw ? 'Imefichwa mtandaoni' : 'Hidden online')
                        : '${avail.label(sw)} · ${store.onlineListedCount} ${sw ? 'bidhaa' : 'items'}${pending > 0 ? ' · $pending ${sw ? 'oda' : 'orders'}' : ''}';
                    return SqRow(
                      minHeight: 56,
                      leading: Icon(
                        SqIcons.onlineStore,
                        size: 21,
                        color: SqColors.ink,
                      ),
                      title: sw ? 'Duka Mtandaoni' : 'Online Store',
                      subtitle: statusSummary,
                      showChevron: true,
                      onTap: () => _push(const SquareOnlineStoreScreen()),
                    );
                  },
                ),

                if (!isCurrentAdmin &&
                    (store.staffMembers.length > 1 || store.hasAnyStaffPins))
                  SqRow(
                    minHeight: 50,
                    leading: Icon(SqIcons.lock,
                        size: 20, color: SqColors.ink),
                    title: sw ? 'Badili mhudumu / Funga rejista' : 'Switch cashier / Lock',
                    subtitle: store.currentUser?.name.isNotEmpty == true
                        ? store.currentUser!.name
                        : null,
                    showChevron: true,
                    onTap: () => SquareQuickSwitchSheet.show(context),
                  ),

                if (canManagePayments)
                  SqRow(
                    minHeight: 52,
                    showDivider: openShift == null,
                    leading: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: openShift != null
                            ? SqColors.positiveFg
                            : SqColors.inkMuted,
                      ),
                    ),
                    title: openShift != null
                        ? '${openShift.register} · ${sw ? 'Zamu wazi' : 'Shift open'}'
                        : (sw ? 'Hakuna zamu iliyo wazi' : 'Drawer closed'),
                    trailing: Text(
                      openShift != null
                          ? (sw ? 'Simamia' : 'Manage')
                          : (sw ? 'Anza' : 'Start'),
                      style: SqText.rowAmount.copyWith(
                        fontSize: 13.5,
                        color: SqColors.accentBlue,
                      ),
                    ),
                    showChevron: true,
                    onTap: () => _push(const SquareCashDrawerScreen()),
                  ),

                // Setup Guide row (shown until all 4 milestones are done)
                if (canManageSettings && setupDone < setupTotal)
                  SqRow(
                    leading: Icon(Icons.checklist_rounded,
                        size: 20, color: SqColors.ink),
                    title: sw ? 'Mwongozo wa kuanza' : 'Setup Guide',
                    trailing: Text(
                      '$setupDone / $setupTotal',
                      style: SqText.rowSubtitle,
                    ),
                    showChevron: true,
                    onTap: () => SquareSetupGuideSheet.show(context),
                  ),

                // 2. Daily Merchant Operations
                SqSectionHeader(
                  title: sw ? 'SHUGHULI ZA DUKA' : 'STORE OPERATIONS',
                  subtleBackground: true,
                ),
                SqRow(
                  leading: Icon(SqIcons.customers,
                      size: 21, color: SqColors.ink),
                  title: canManagePayments
                      ? (sw ? 'Wateja na Madeni' : 'Customers & Credit')
                      : (sw ? 'Wateja' : 'Customers'),
                  subtitle: debtorCount > 0
                      ? (sw
                          ? 'Wateja $debtorCount wana deni'
                          : '$debtorCount with balance due')
                      : null,
                  showChevron: true,
                  onTap: () => _push(const SquareCustomersScreen()),
                ),
                if (canManagePayments)
                  SqRow(
                    leading: Icon(SqIcons.expenses,
                        size: 21, color: SqColors.ink),
                    title: sw ? 'Matumizi' : 'Expenses',
                    showChevron: true,
                    onTap: () => _push(const SquareExpensesScreen()),
                  ),
                if (store.hasPermission('Manage Inventory'))
                  SqRow(
                    leading: Icon(SqIcons.suppliers,
                        size: 21, color: SqColors.ink),
                    title: sw ? 'Wasambazaji na Mizigo' : 'Suppliers & Stock',
                    showChevron: true,
                    showDivider: showAccounting,
                    onTap: () => _push(const SquareSuppliersScreen()),
                  ),
                if (showAccounting)
                  SqRow(
                    leading: Icon(SqIcons.accounting,
                        size: 21, color: SqColors.ink),
                    title: sw ? 'Uhasibu' : 'Accounting',
                    showChevron: true,
                    showDivider: false,
                    onTap: () => _push(const SquareAccountingScreen()),
                  ),

                // 3. Team, Settings & Support
                SqSectionHeader(
                  title: sw ? 'USIMAMIZI' : 'MANAGEMENT',
                  subtleBackground: true,
                ),
                if (store.hasPermission('Manage Staff'))
                  SqRow(
                    leading: Icon(SqIcons.staff,
                        size: 21, color: SqColors.ink),
                    title: sw ? 'Timu na Wafanyakazi' : 'Team',
                    trailing: Text(
                      '${store.staffMembers.length}',
                      style: SqText.rowSubtitle,
                    ),
                    showChevron: true,
                    onTap: () => _push(const SquareTeamScreen()),
                  ),
                if (canManageSettings)
                  SqRow(
                    leading: Icon(SqIcons.settings,
                        size: 21, color: SqColors.ink),
                    title: sw ? 'Mipangilio' : 'Settings',
                    showChevron: true,
                    onTap: () => _push(const SquareSettingsScreen()),
                  ),
                SqRow(
                  leading: Icon(SqIcons.support,
                      size: 21, color: SqColors.ink),
                  title: sw ? 'Msaada' : 'Support',
                  showChevron: true,
                  onTap: () => _push(const SquareSupportScreen()),
                ),
                SqRow(
                  leading: Icon(Icons.star_outline_rounded,
                      size: 21, color: SqColors.ink),
                  title: sw ? 'Kadiria kwenye Play Store' : 'Rate on Play Store',
                  subtitle: sw
                      ? 'Shiriki maoni yako kuhusu Aza POS'
                      : 'Share your feedback on Google Play',
                  showChevron: true,
                  onTap: () => _openPlayStoreRating(sw),
                ),
                FutureBuilder<({int pending, int failed})>(
                  future: store.syncHealth(),
                  builder: (context, snap) {
                    final pending = snap.data?.pending ?? 0;
                    final failed = snap.data?.failed ?? 0;
                    final hasIssue = failed > 0 || pending > 0;
                    return SqRow(
                      minHeight: 50,
                      leading: Icon(
                        hasIssue
                            ? Icons.cloud_sync_outlined
                            : Icons.cloud_done_outlined,
                        size: 20,
                        color: hasIssue
                            ? SqColors.warningFg
                            : SqColors.positiveFg,
                      ),
                      title: sw ? 'Usawazishaji' : 'Sync',
                      trailing: Text(
                        hasIssue
                            ? (sw
                                ? '$pending zinasubiri'
                                : '$pending pending')
                            : (sw ? 'Imesawazishwa' : 'Synced'),
                        style: SqText.rowSubtitle.copyWith(
                          color: hasIssue
                              ? SqColors.warningFg
                              : SqColors.inkMuted,
                        ),
                      ),
                      showDivider: false,
                      onTap: () async {
                        try {
                          if (hasIssue) {
                            await store.retryFailedSync();
                          } else {
                            await store.refreshFromServer();
                          }
                          if (context.mounted) {
                            showSqToast(
                              context,
                              sw
                                  ? 'Usawazishaji umekamilika'
                                  : 'Sync completed',
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            showSqToast(context, e.toString(), isError: true);
                          }
                        }
                      },
                    );
                  },
                ),

                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SqSecondaryPillButton(
                    label: _signingOut
                        ? (sw ? 'Inaondoka…' : 'Signing out…')
                        : (sw ? 'Ondoka' : 'Sign Out'),
                    destructive: true,
                    onPressed: _signingOut ? null : () => _confirmSignOut(sw),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
