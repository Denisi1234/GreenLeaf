import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../service/esc_pos_receipt_builder.dart';
import '../../service/pos_local_store.dart';
import '../../service/thermal_printer_service.dart';
import '../core/square_core.dart';
import '../more/square_cash_drawer_screen.dart';
import '../more/square_team_screen.dart';
import '../receipt/square_receipt_preview_screen.dart';

/// Fast Square-style cashier switcher & register PIN lock sheet.
/// Lets team members switch operators in seconds without signing out of the
/// store or interrupting cloud sync.
class SquareQuickSwitchSheet extends StatefulWidget {
  const SquareQuickSwitchSheet({super.key, this.lockMode = false});

  final bool lockMode;

  static Future<bool?> show(BuildContext context, {bool lockMode = false}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: !lockMode,
      enableDrag: !lockMode,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.88,
        ),
        child: SquareQuickSwitchSheet(lockMode: lockMode),
      ),
    );
  }

  @override
  State<SquareQuickSwitchSheet> createState() => _SquareQuickSwitchSheetState();
}

class _SquareQuickSwitchSheetState extends State<SquareQuickSwitchSheet> {
  StaffMemberData? _pinTarget;
  bool _directPinMode = false;
  String _pinDigits = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    if (widget.lockMode && store.hasAnyStaffPins) {
      _directPinMode = true;
    }
  }

  Future<void> _appendDigit(String d) async {
    if (_pinDigits.length >= 6) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pinDigits += d;
      _error = null;
    });
    if (_pinDigits.length >= 4) {
      await _trySubmitPin(autoOnly: true);
    }
  }

  void _backspace() {
    if (_pinDigits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pinDigits = _pinDigits.substring(0, _pinDigits.length - 1);
      _error = null;
    });
  }

  Future<void> _trySubmitPin({bool autoOnly = false}) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    if (_pinDigits.length < 4) {
      if (!autoOnly) {
        setState(() {
          _error = sw ? 'Weka PIN ya tarakimu 4–6' : 'Enter a 4–6 digit PIN';
        });
      }
      return;
    }

    if (_pinTarget != null) {
      final ok = await store.switchCashier(_pinTarget!.id, pin: _pinDigits);
      if (ok && mounted) {
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(true);
        showSqToast(
          context,
          sw
              ? 'Umebadili mhudumu: ${_pinTarget!.name}'
              : 'Switched to ${_pinTarget!.name}',
        );
        return;
      }
      if (!autoOnly || _pinDigits.length == 6) {
        HapticFeedback.heavyImpact();
        setState(() {
          _pinDigits = '';
          _error = sw ? 'PIN si sahihi' : 'Incorrect PIN';
        });
      }
      return;
    }

    final matched = await store.switchCashierByPin(_pinDigits);
    if (matched != null && mounted) {
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(true);
      showSqToast(
        context,
        sw ? 'Karibu, ${matched.name}' : 'Signed in as ${matched.name}',
      );
      return;
    }
    if (!autoOnly || _pinDigits.length == 6) {
      HapticFeedback.heavyImpact();
      setState(() {
        _pinDigits = '';
        _error = sw ? 'Hakuna mhudumu mwenye PIN hii' : 'Invalid register PIN';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currentMember = store.currentUser;
    final currentRole = currentMember == null
        ? null
        : store.staffRoleById(currentMember.roleId);
    final isCurrentAdmin = (currentRole?.isOwnerAdmin ?? false) ||
        store.hasPermission('System Settings');
    final activeStaff = store.staffMembers.where((s) {
      if (!s.isActive) return false;
      final role = store.staffRoleById(s.roleId);
      final targetIsPrivileged = (role?.isOwnerAdmin ?? false) ||
          (role?.permissions.contains('Manage Staff') ?? false) ||
          (role?.permissions.contains('System Settings') ?? false);
      // Admins stay in the Admin interface (never switch into cashier views).
      if (isCurrentAdmin) {
        return s.id == currentMember?.id || targetIsPrivileged;
      }
      // Cashiers cannot 1-tap switch into an Admin without PIN protection.
      if (targetIsPrivileged && !store.hasStaffPin(s.id)) {
        return false;
      }
      return true;
    }).toList();
    final currentId = currentMember?.id;

    if (_pinTarget != null || _directPinMode) {
      final title = _pinTarget != null
          ? _pinTarget!.name
          : (sw ? 'Ingiza PIN ya rejista' : 'Enter register PIN');
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: title,
                useBack: !(widget.lockMode && _pinTarget == null),
                onClose: () {
                  if (_pinTarget != null) {
                    setState(() {
                      _pinTarget = null;
                      _pinDigits = '';
                      _error = null;
                    });
                  } else if (!widget.lockMode) {
                    setState(() {
                      _directPinMode = false;
                      _pinDigits = '';
                      _error = null;
                    });
                  }
                },
                actionLabel:
                    _pinDigits.length >= 4 ? (sw ? 'Ingia' : 'Unlock') : null,
                onAction:
                    _pinDigits.length >= 4 ? () => _trySubmitPin() : null,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (i) {
                        final filled = i < _pinDigits.length;
                        return Container(
                          width: 14,
                          height: 14,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled ? SqColors.ink : Colors.transparent,
                            border: Border.all(
                              color: _error != null
                                  ? SqColors.negativeFg
                                  : SqColors.ink,
                              width: 1.5,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 20,
                      child: Text(
                        _error ??
                            (sw
                                ? 'Weka PIN ya tarakimu 4–6'
                                : 'Enter 4–6 digit team passcode'),
                        style: SqText.rowSubtitle.copyWith(
                          color: _error != null
                              ? SqColors.negativeFg
                              : SqColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: SqColors.divider),
              _PinPadGrid(
                onDigit: _appendDigit,
                onClear: () => setState(() {
                  _pinDigits = '';
                  _error = null;
                }),
                onBackspace: _backspace,
              ),
              if (widget.lockMode && activeStaff.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: TextButton(
                    onPressed: () => setState(() {
                      _directPinMode = false;
                      _pinTarget = null;
                      _pinDigits = '';
                      _error = null;
                    }),
                    child: Text(
                      sw ? 'Chagua mhudumu kutoka orodha' : 'Choose from team list',
                      style: SqText.button.copyWith(
                        fontSize: 13.5,
                        color: SqColors.accentBlue,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SqModalHeader(
            title: sw ? 'Badili mhudumu' : 'Switch team member',
            actionLabel: store.hasAnyStaffPins
                ? (sw ? 'Tumia PIN' : 'Use PIN')
                : null,
            onAction: store.hasAnyStaffPins
                ? () => setState(() {
                      _directPinMode = true;
                      _pinDigits = '';
                      _error = null;
                    })
                : null,
          ),
          Flexible(
            child: (activeStaff.isEmpty ||
                    (isCurrentAdmin && activeStaff.length <= 1))
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isCurrentAdmin
                              ? (sw
                                  ? 'Msimamizi anabaki kwenye muonekano wa Admin. Tazama zamu na mauzo ya wafanyakazi kupitia Timu.'
                                  : 'Admin accounts stay in the Admin view. Inspect employee shifts and sales from Team.')
                              : (sw
                                  ? 'Hakuna wahudumu wengine wanaopatikana hapa.'
                                  : 'No other eligible team members to switch to here.'),
                          style: SqText.rowSubtitle,
                          textAlign: TextAlign.center,
                        ),
                        if (isCurrentAdmin &&
                            store.hasPermission('Manage Staff')) ...[
                          const SizedBox(height: 12),
                          SqSecondaryPillButton(
                            label: sw
                                ? 'Tazama Timu na Wafanyakazi'
                                : 'View Team & Employees',
                            onPressed: () {
                              Navigator.of(context).pop(false);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const SquareTeamScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: activeStaff.length,
                    itemBuilder: (_, index) {
                      final member = activeStaff[index];
                      final isCurrent = member.id == currentId;
                      final hasPin = store.hasStaffPin(member.id);
                      final roleTitle =
                          store.staffRoleById(member.roleId)?.title ?? '';
                      return SqRow(
                        minHeight: 62,
                        leading: SqAvatar(
                          name: member.name,
                          size: 38,
                        ),
                        title: member.name,
                        subtitle: [
                          if (roleTitle.isNotEmpty) roleTitle,
                          if (hasPin) (sw ? 'PIN' : 'PIN'),
                        ].join(' · '),
                        trailing: isCurrent
                            ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                            : Icon(
                                hasPin ? SqIcons.lock : SqIcons.chevronRight,
                                size: 18,
                                color: SqColors.inkMuted,
                              ),
                        onTap: isCurrent
                            ? () => Navigator.of(context).pop(false)
                            : () async {
                                if (hasPin) {
                                  setState(() {
                                    _pinTarget = member;
                                    _pinDigits = '';
                                    _error = null;
                                  });
                                  return;
                                }
                                final ok = await store.switchCashier(member.id);
                                if (ok && context.mounted) {
                                  HapticFeedback.mediumImpact();
                                  Navigator.of(context).pop(true);
                                  showSqToast(
                                    context,
                                    sw
                                        ? 'Umebadili mhudumu: ${member.name}'
                                        : 'Switched to ${member.name}',
                                  );
                                }
                              },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _PinPadGrid extends StatelessWidget {
  const _PinPadGrid({
    required this.onDigit,
    required this.onClear,
    required this.onBackspace,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onClear;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    Widget keyBtn(String label, VoidCallback onTap, {IconData? icon}) {
      return Expanded(
        child: SizedBox(
          height: 58,
          child: Material(
            color: SqColors.canvas,
            child: InkWell(
              onTap: onTap,
              child: Center(
                child: icon != null
                    ? Icon(icon, size: 22, color: SqColors.ink)
                    : Text(
                        label,
                        style: SqText.keypadDigit.copyWith(fontSize: 24),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    Widget row(List<Widget> children) => Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                SizedBox(
                  height: 58,
                  child: VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: SqColors.hairline,
                  ),
                ),
              children[i],
            ],
          ],
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([
          keyBtn('1', () => onDigit('1')),
          keyBtn('2', () => onDigit('2')),
          keyBtn('3', () => onDigit('3')),
        ]),
        Divider(height: 1, thickness: 1, color: SqColors.hairline),
        row([
          keyBtn('4', () => onDigit('4')),
          keyBtn('5', () => onDigit('5')),
          keyBtn('6', () => onDigit('6')),
        ]),
        Divider(height: 1, thickness: 1, color: SqColors.hairline),
        row([
          keyBtn('7', () => onDigit('7')),
          keyBtn('8', () => onDigit('8')),
          keyBtn('9', () => onDigit('9')),
        ]),
        Divider(height: 1, thickness: 1, color: SqColors.hairline),
        row([
          keyBtn('C', onClear),
          keyBtn('0', () => onDigit('0')),
          keyBtn('', onBackspace, icon: Icons.backspace_outlined),
        ]),
      ],
    );
  }
}

/// Fast 1-tap Store / Location switcher modal sheet.
class SquareBranchSwitcherSheet extends StatelessWidget {
  const SquareBranchSwitcherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.75,
        ),
        child: const SquareBranchSwitcherSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final locations =
        store.canSwitchStores ? store.stores : [store.activeStore];

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SqModalHeader(
            title: sw ? 'Badili tawi' : 'Switch location',
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: locations.length,
              itemBuilder: (_, index) {
                final loc = locations[index];
                final isActive = loc.id == store.activeStoreId;
                return SqRow(
                  minHeight: 60,
                  leading: Icon(
                    SqIcons.store,
                    size: 20,
                    color: isActive ? SqColors.ink : SqColors.inkMuted,
                  ),
                  title: loc.name,
                  subtitle: loc.address.isNotEmpty
                      ? loc.address
                      : (loc.contact.isNotEmpty ? loc.contact : null),
                  trailing: isActive
                      ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                      : null,
                  showChevron: !isActive,
                  onTap: () async {
                    if (!isActive) {
                      await store.switchStore(loc.id);
                    }
                    if (context.mounted) {
                      Navigator.of(context).pop();
                      if (!isActive) {
                        showSqToast(
                          context,
                          sw
                              ? 'Umehamia ${loc.name}'
                              : 'Switched to ${loc.name}',
                        );
                      }
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive Register Status HUD opened from Checkout's top status bar.
class SquareRegisterStatusSheet extends StatelessWidget {
  const SquareRegisterStatusSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.80,
        ),
        child: const SquareRegisterStatusSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final prefs = store.storePreferences;
    final hasPrinter = prefs.thermalPrinterAddress.trim().isNotEmpty;
    final openShift = store.openShift;
    final cashierName = store.currentUser?.name.trim().isNotEmpty == true
        ? store.currentUser!.name.trim()
        : (store.profile.ownerName.isNotEmpty
            ? store.profile.ownerName
            : 'Cashier');

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SqModalHeader(
            title: sw ? 'Hali ya rejista' : 'Register status',
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                SqRow(
                  leading: Icon(
                    SqIcons.print,
                    size: 20,
                    color: hasPrinter ? SqColors.positiveFg : SqColors.inkMuted,
                  ),
                  title: sw ? 'Printa ya risiti' : 'Receipt printer',
                  subtitle: hasPrinter
                      ? '${prefs.thermalPrinterName.isNotEmpty ? prefs.thermalPrinterName : prefs.thermalPrinterAddress} · ${prefs.thermalPaperWidthMm}mm'
                      : (sw ? 'Haijachaguliwa' : 'Not connected'),
                  showChevron: true,
                  onTap: () async {
                    final picked = await showSquarePrinterPicker(context);
                    if (picked != null && context.mounted) {
                      try {
                        await store.setStorePreferences(
                          prefs.copyWith(
                            thermalPrinterName: picked.name,
                            thermalPrinterAddress: picked.address,
                          ),
                        );
                        if (context.mounted) {
                          showSqToast(
                            context,
                            sw
                                ? 'Printa imehifadhiwa: ${picked.name}'
                                : 'Saved printer: ${picked.name}',
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          showSqToast(context, e.toString(), isError: true);
                        }
                      }
                    }
                  },
                ),
                if (hasPrinter)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: SqOutlinedActionButton(
                            height: 40,
                            label: sw ? 'Chapisha jaribio' : 'Test print',
                            onPressed: () async {
                              try {
                                await ThermalPrinterService.instance
                                    .printTestTicket(
                                  address: prefs.thermalPrinterAddress,
                                  storeName: store.activeStoreName,
                                  paperWidth: ThermalPaperWidth.fromMm(
                                    prefs.thermalPaperWidthMm,
                                  ),
                                );
                                if (context.mounted) {
                                  showSqToast(
                                    context,
                                    sw
                                        ? 'Tiketi ya jaribio imetumwa'
                                        : 'Test ticket sent',
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  showSqToast(
                                    context,
                                    e.toString(),
                                    isError: true,
                                  );
                                }
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SqOutlinedActionButton(
                            height: 40,
                            label: sw ? 'Fungua droo' : 'Open drawer',
                            onPressed: () async {
                              try {
                                await ThermalPrinterService.instance
                                    .openCashDrawer(
                                  address: prefs.thermalPrinterAddress,
                                );
                                if (context.mounted) {
                                  showSqToast(
                                    context,
                                    sw ? 'Droo imefunguliwa' : 'Cash drawer kicked',
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  showSqToast(
                                    context,
                                    e.toString(),
                                    isError: true,
                                  );
                                }
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                SqRow(
                  leading: Icon(
                    SqIcons.register,
                    size: 20,
                    color: openShift != null
                        ? SqColors.positiveFg
                        : SqColors.inkMuted,
                  ),
                  title: sw ? 'Droo ya fedha' : 'Cash drawer',
                  subtitle: openShift != null
                      ? '${openShift.register} · ${sw ? 'Zamu iko wazi' : 'Shift open'}'
                      : (sw ? 'Hakuna zamu iliyo wazi' : 'No open shift'),
                  showChevron: true,
                  onTap: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SquareCashDrawerScreen(),
                      ),
                    );
                  },
                ),
                Builder(
                  builder: (context) {
                    final currentMember = store.currentUser;
                    final currentRole = currentMember == null
                        ? null
                        : store.staffRoleById(currentMember.roleId);
                    final isCurrentAdmin = (currentRole?.isOwnerAdmin ?? false) ||
                        store.hasPermission('System Settings');
                    return SqRow(
                      leading: Icon(
                        SqIcons.staff,
                        size: 20,
                        color: SqColors.ink,
                      ),
                      title: isCurrentAdmin
                          ? (sw ? 'Msimamizi / Timu' : 'Admin / Team')
                          : (sw ? 'Mhudumu' : 'Cashier'),
                      subtitle: cashierName,
                      showChevron: true,
                      onTap: () {
                        Navigator.of(context).pop();
                        if (isCurrentAdmin && store.hasPermission('Manage Staff')) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SquareTeamScreen(),
                            ),
                          );
                        } else {
                          SquareQuickSwitchSheet.show(context);
                        }
                      },
                    );
                  },
                ),
                if (store.stores.length > 1 && store.canSwitchStores)
                  SqRow(
                    leading: Icon(
                      SqIcons.store,
                      size: 20,
                      color: SqColors.ink,
                    ),
                    title: sw ? 'Tawi' : 'Location',
                    subtitle: store.activeStoreName,
                    showChevron: true,
                    onTap: () {
                      Navigator.of(context).pop();
                      SquareBranchSwitcherSheet.show(context);
                    },
                  ),
                SqRow(
                  leading: Icon(
                    SqIcons.sync,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Usawazishaji' : 'Sync now',
                  showDivider: false,
                  showChevron: true,
                  onTap: () async {
                    try {
                      await store.refreshFromServer();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        showSqToast(
                          context,
                          sw ? 'Data imesawazishwa' : 'Data synced',
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        showSqToast(context, e.toString(), isError: true);
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
