import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../utils/currency_formatter.dart';
import '../auth/square_password_strength.dart';
import '../core/square_core.dart';
import '../transactions/square_transaction_detail_screen.dart';

/// Brand-new 100% Square POS Mobile Team & Roles screen.
/// Replaces legacy StaffManagementPage, AddEditStaffPage, StaffMemberDetailsPage, RoleDetailsPage.
class SquareTeamScreen extends StatefulWidget {
  const SquareTeamScreen({super.key});

  @override
  State<SquareTeamScreen> createState() => _SquareTeamScreenState();
}

class _SquareTeamScreenState extends State<SquareTeamScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _tab = 0; // 0 = Members, 1 = Roles
  String _query = '';
  StaffStatus? _statusFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openForm(PosLocalStore store, [StaffMemberData? existing]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SquareTeamMemberFormScreen(
          existing: existing,
          roles: store.staffRoles,
        ),
      ),
    );
  }

  Future<void> _openMemberSheet(
    PosLocalStore store,
    StaffMemberData member,
  ) async {
    final sw = store.languageCode == 'sw';
    final role = store.staffRoleById(member.roleId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SqModalHeader(
              title: member.name,
              subtitle: role?.title ?? (sw ? 'Mfanyakazi' : 'Team member'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (member.username.trim().isNotEmpty)
                    _DetailLine(
                      label: sw ? 'Jina la kuingia' : 'Username',
                      value: '@${member.username.trim()}',
                    ),
                  if (member.phone.trim().isNotEmpty)
                    _DetailLine(
                      label: sw ? 'Simu' : 'Phone',
                      value: member.phone.trim(),
                    ),
                  if (member.email.trim().isNotEmpty)
                    _DetailLine(
                      label: sw ? 'Barua pepe' : 'Email',
                      value: member.email.trim(),
                    ),
                  if (member.jobTitle.trim().isNotEmpty)
                    _DetailLine(
                      label: sw ? 'Cheo' : 'Title',
                      value: member.jobTitle.trim(),
                    ),
                  _DetailLine(
                    label: sw ? 'Hali' : 'Status',
                    value: member.status.localized(sw),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: SqColors.divider),
            SqRow(
              leading: Icon(Icons.insights_outlined,
                  size: 20, color: SqColors.ink),
              title: sw
                  ? 'Tazama zamu, mauzo na shughuli'
                  : 'View shifts, sales & activity',
              showChevron: true,
              onTap: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SquareStaffActivityScreen(member: member),
                  ),
                );
              },
            ),
            SqRow(
              leading: Icon(Icons.edit_outlined,
                  size: 20, color: SqColors.ink),
              title: sw ? 'Hariri taarifa' : 'Edit member',
              showChevron: true,
              onTap: () {
                Navigator.of(ctx).pop();
                _openForm(store, member);
              },
            ),
            if (member.id != store.currentUser?.id) ...[
              SqRow(
                leading: Icon(
                  member.isActive
                      ? Icons.pause_circle_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 20,
                  color: SqColors.ink,
                ),
                title: member.isActive
                    ? (sw ? 'Weka hafifu (Inactive)' : 'Set inactive')
                    : (sw ? 'Washa tena (Active)' : 'Set active'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final next = member.isActive
                      ? StaffStatus.inactive
                      : StaffStatus.active;
                  await store.setStaffStatus(member.id, next);
                  if (mounted) {
                    showSqToast(
                      context,
                      '${member.name} · ${next.localized(sw)}',
                    );
                  }
                },
              ),
              SqRow(
                leading: Icon(Icons.delete_outline_rounded,
                    size: 20, color: SqColors.negativeFg),
                title: sw ? 'Ondoa kwenye timu' : 'Remove member',
                titleColor: SqColors.negativeFg,
                showDivider: false,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _confirmDelete(store, member);
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    PosLocalStore store,
    StaffMemberData member,
  ) async {
    final sw = store.languageCode == 'sw';
    final confirmed = await showSqConfirmSheet(
      context,
      title: sw ? 'Ondoa mfanyakazi?' : 'Remove team member?',
      message: sw
          ? 'Ondoa ${member.name} kwenye duka hili? Hatua hii haiwezi kutenduliwa.'
          : 'Remove ${member.name} from this store? This cannot be undone.',
      cancelLabel: sw ? 'Ghairi' : 'Cancel',
      confirmLabel: sw ? 'Ondoa' : 'Remove',
    );
    if (confirmed && mounted) {
      await store.deleteStaffMember(member.id);
      if (mounted) {
        showSqToast(
          context,
          sw ? '${member.name} ameondolewa' : '${member.name} removed',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final q = _query.trim().toLowerCase();

    final members = store.staffMembers.where((m) {
      if (_statusFilter != null && m.status != _statusFilter) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.phone.toLowerCase().contains(q) ||
          m.email.toLowerCase().contains(q) ||
          m.username.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) {
        final s = a.status.index.compareTo(b.status.index);
        return s != 0 ? s : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final roles = store.staffRoles;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Timu' : 'Team',
            subtitle: store.stores.length > 1 ? store.activeStoreName : null,
            showBack: true,
            showDivider: false,
            actions: [
              SizedBox(
                height: 36,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SqColors.primary,
                    foregroundColor: SqColors.onPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    elevation: 0,
                  ),
                  onPressed: () {
                    if (_tab == 0) {
                      _openForm(store);
                    } else {
                      _openRoleEditor(context, store, null, sw);
                    }
                  },
                  child: Text(
                    _tab == 0
                        ? (sw ? 'Ongeza' : 'Add member')
                        : (sw ? 'Nafasi mpya' : 'Add role'),
                    style: SqText.label.copyWith(color: SqColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
          SqModeTabs(
            tabs: [
              sw
                  ? 'Wafanyakazi (${store.staffMembers.length})'
                  : 'Members (${store.staffMembers.length})',
              sw ? 'Nafasi (${roles.length})' : 'Roles (${roles.length})',
            ],
            selectedIndex: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          if (_tab == 0) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqSearchField(
                    controller: _searchCtrl,
                    hintText: sw ? 'Tafuta mfanyakazi' : 'Search team members',
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () => setState(() => _query = ''),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        SqFilterChip(
                          label: sw ? 'Wote' : 'All',
                          selected: _statusFilter == null,
                          onTap: () => setState(() => _statusFilter = null),
                        ),
                        const SizedBox(width: 8),
                        for (final st in StaffStatus.values) ...[
                          SqFilterChip(
                            label: st.localized(sw),
                            selected: _statusFilter == st,
                            onTap: () => setState(() => _statusFilter = st),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: SqColors.divider),
            Expanded(
              child: members.isEmpty
                  ? Center(
                      child: Text(
                        sw ? 'Hakuna wafanyakazi' : 'No team members found',
                        style: SqText.rowSubtitle,
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 28),
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final m = members[index];
                        final role = store.staffRoleById(m.roleId);
                        final sub = [
                          if (role != null) role.title,
                          if (m.username.trim().isNotEmpty)
                            '@${m.username.trim()}',
                          if (m.phone.trim().isNotEmpty) m.phone.trim(),
                        ].join(' · ');
                        return SqRow(
                          minHeight: 64,
                          leading: SqAvatar(name: m.name, size: 40),
                          title: m.name,
                          subtitle: sub,
                          trailing: m.isActive
                              ? null
                              : SqStatusPill(
                                  label: m.status.localized(sw),
                                  tone: SqTone.neutral,
                                ),
                          showChevron: true,
                          onTap: () => _openMemberSheet(store, m),
                        );
                      },
                    ),
            ),
          ] else ...[
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 28),
                itemCount: roles.length,
                itemBuilder: (context, index) {
                  final role = roles[index];
                  final count = store.staffMembers
                      .where((m) => m.roleId == role.id)
                      .length;
                  return SqRow(
                    minHeight: 64,
                    title: role.title,
                    subtitle: role.permissions.isEmpty
                        ? role.subtitle
                        : role.permissions.take(4).join(' · '),
                    trailing: Text(
                      '$count',
                      style: SqText.rowSubtitle,
                    ),
                    showChevron: true,
                    onTap: () => _openRoleEditor(context, store, role, sw),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openRoleEditor(
    BuildContext context,
    PosLocalStore store,
    StaffRoleData? existing,
    bool sw,
  ) async {
    final isLockedOwner = existing?.isOwnerAdmin ?? false;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final subCtrl = TextEditingController(text: existing?.subtitle ?? '');
    final selected = Set<String>.from(
      existing?.permissions ?? const <String>['View Sales'],
    );
    final assignedCount =
        existing == null ? 0 : store.staffMembersForRole(existing.id).length;

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [titleCtrl, subCtrl],
        builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.88,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqModalHeader(
                    title: existing == null
                        ? (sw ? 'Nafasi mpya' : 'Create role')
                        : existing.title,
                    subtitle: isLockedOwner
                        ? (sw
                            ? 'Mmiliki ana ruhusa zote'
                            : 'Owner has full permissions')
                        : existing?.subtitle,
                    actionLabel: isLockedOwner
                        ? null
                        : (sw ? 'Hifadhi' : 'Save'),
                    onAction: isLockedOwner
                        ? null
                        : () {
                            if (titleCtrl.text.trim().isEmpty) {
                              showSqToast(
                                sheetCtx,
                                sw
                                    ? 'Weka jina la nafasi'
                                    : 'Role name is required',
                                isError: true,
                              );
                              return;
                            }
                            Navigator.of(sheetCtx).pop('save');
                          },
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 20),
                      children: [
                        if (!isLockedOwner)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                TextField(
                                  controller: titleCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: InputDecoration(
                                    labelText:
                                        sw ? 'Jina la nafasi *' : 'Role name *',
                                    hintText:
                                        sw ? 'mf. Msimamizi' : 'e.g. Shift Lead',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: subCtrl,
                                  decoration: InputDecoration(
                                    labelText: sw ? 'Maelezo' : 'Description',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SqSectionHeader(
                          title: sw
                              ? 'RUHUSA (${selected.length}/${store.staffPermissionCatalog.length})'
                              : 'PERMISSIONS (${selected.length}/${store.staffPermissionCatalog.length})',
                          subtleBackground: true,
                        ),
                        for (final perm in store.staffPermissionCatalog)
                          SqSwitchRow(
                            title: perm,
                            value: isLockedOwner || selected.contains(perm),
                            onChanged: isLockedOwner
                                ? (_) {}
                                : (v) => setSheet(() {
                                      if (v) {
                                        selected.add(perm);
                                      } else {
                                        selected.remove(perm);
                                      }
                                    }),
                          ),
                        if (existing != null && !isLockedOwner) ...[
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: SqSecondaryPillButton(
                              label: assignedCount > 0
                                  ? (sw
                                      ? 'Haiwezi kufutwa (ina wafanyakazi $assignedCount)'
                                      : 'In use by $assignedCount member${assignedCount == 1 ? '' : 's'}')
                                  : (sw ? 'Futa nafasi' : 'Delete role'),
                              destructive: assignedCount == 0,
                              onPressed: assignedCount > 0
                                  ? null
                                  : () => Navigator.of(sheetCtx).pop('delete'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );

    final nextTitle = titleCtrl.text.trim();
    final nextSub = subCtrl.text.trim();

    if (action == null || !context.mounted) return;
    if (action == 'delete' && existing != null) {
      await store.deleteStaffRole(existing.id);
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Nafasi imefutwa' : 'Role deleted',
        );
      }
      return;
    }
    if (action == 'save') {
      final perms = store.staffPermissionCatalog
          .where((p) => selected.contains(p))
          .toList();
      if (existing == null) {
        final slug = nextTitle
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
            .replaceAll(RegExp(r'^-|-$'), '');
        await store.saveStaffRole(
          StaffRoleData(
            id: 'role-${slug.isEmpty ? DateTime.now().millisecondsSinceEpoch : slug}-${DateTime.now().millisecondsSinceEpoch % 1000}',
            title: nextTitle,
            subtitle: nextSub,
            permissions: perms,
            sortOrder: store.staffRoles.length,
          ),
        );
      } else {
        await store.saveStaffRole(
          existing.copyWith(
            title: nextTitle,
            subtitle: nextSub,
            permissions: perms,
          ),
        );
        await store.updateStaffRolePermissions(existing.id, perms);
      }
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Nafasi imehifadhiwa' : 'Role saved',
        );
      }
    }
  }
}

class TeamMemberExtraDetails {
  const TeamMemberExtraDetails({
    required this.phone,
    required this.email,
    required this.jobTitle,
    required this.employeeNumber,
    required this.department,
    required this.status,
    required this.pin,
    required this.clearPin,
  });

  final String phone;
  final String email;
  final String jobTitle;
  final String employeeNumber;
  final String department;
  final StaffStatus status;
  final String pin;
  final bool clearPin;
}

/// Clean, focused Add / Edit Team Member screen.
/// Keeps only Full name, Role, and Sign-in credentials upfront; phone, email,
/// job title, employee #, department, status, and register PIN live on the
/// dedicated supporting screen (`SquareTeamMemberMoreScreen`).
class SquareTeamMemberFormScreen extends StatefulWidget {
  const SquareTeamMemberFormScreen({
    super.key,
    this.existing,
    required this.roles,
  });

  final StaffMemberData? existing;
  final List<StaffRoleData> roles;

  @override
  State<SquareTeamMemberFormScreen> createState() =>
      _SquareTeamMemberFormScreenState();
}

class _SquareTeamMemberFormScreenState
    extends State<SquareTeamMemberFormScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _usernameCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  late String _phone;
  late String _email;
  late String _jobTitle;
  late String _empNo;
  late String _dept;
  String _pin = '';
  late String? _roleId;
  late StaffStatus _status;
  bool _clearPin = false;
  bool _obscure = true;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    _nameCtrl = TextEditingController(text: m?.name ?? '');
    _usernameCtrl = TextEditingController(text: m?.username ?? '');
    _phone = m?.phone ?? '';
    _email = m?.email ?? '';
    _jobTitle = m?.jobTitle ?? '';
    _empNo = m?.employeeNumber ?? '';
    _dept = m?.department ?? '';
    _status = m?.status ?? StaffStatus.active;
    _roleId = m?.roleId ??
        (widget.roles.isNotEmpty ? widget.roles.first.id : null);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMoreDetails(bool hasExistingPin) async {
    final res = await Navigator.of(context).push<TeamMemberExtraDetails>(
      MaterialPageRoute<TeamMemberExtraDetails>(
        builder: (_) => SquareTeamMemberMoreScreen(
          initial: TeamMemberExtraDetails(
            phone: _phone,
            email: _email,
            jobTitle: _jobTitle,
            employeeNumber: _empNo,
            department: _dept,
            status: _status,
            pin: _pin,
            clearPin: _clearPin,
          ),
          hasExistingPin: hasExistingPin,
        ),
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _phone = res.phone;
      _email = res.email;
      _jobTitle = res.jobTitle;
      _empNo = res.employeeNumber;
      _dept = res.department;
      _status = res.status;
      _pin = res.pin;
      _clearPin = res.clearPin;
    });
  }

  String _moreSummary(bool sw, bool hasExistingPin) {
    final parts = <String>[];
    if (_phone.trim().isNotEmpty) parts.add(_phone.trim());
    if (_jobTitle.trim().isNotEmpty) parts.add(_jobTitle.trim());
    if (_pin.isNotEmpty || (hasExistingPin && !_clearPin)) {
      parts.add(sw ? 'PIN imewekwa' : 'PIN set');
    }
    if (_status != StaffStatus.active) {
      parts.add(_status.localized(sw));
    }
    if (parts.isEmpty) {
      return sw
          ? 'Simu, barua pepe, cheo, hali na PIN ya rejista'
          : 'Phone, email, job title, status & register PIN';
    }
    return parts.join(' · ');
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final name = _nameCtrl.text.trim();
    final username = _usernameCtrl.text
        .trim()
        .replaceFirst(RegExp(r'^@+'), '')
        .replaceAll(RegExp(r'\s+'), '');
    final password = _passwordCtrl.text;

    if (name.isEmpty) {
      showSqToast(context, sw ? 'Weka jina kamili' : 'Full name is required',
          isError: true);
      return;
    }
    if (_roleId == null) {
      showSqToast(context, sw ? 'Chagua nafasi' : 'Select a role',
          isError: true);
      return;
    }
    if (username.length < 5) {
      showSqToast(
        context,
        sw
            ? 'Jina la kuingia liwe na herufi 5 au zaidi'
            : 'Username must be at least 5 characters',
        isError: true,
      );
      return;
    }
    if (store.staffUsernameExists(username, excludingId: widget.existing?.id)) {
      showSqToast(
        context,
        sw ? 'Jina la kuingia tayari linatumika' : 'Username is already in use',
        isError: true,
      );
      return;
    }
    if (!_isEdit && password.length < 6) {
      showSqToast(
        context,
        sw
            ? 'Nenosiri liwe na herufi 6 au zaidi'
            : 'Password must be at least 6 characters',
        isError: true,
      );
      return;
    }
    if (password.isNotEmpty && password != _confirmCtrl.text) {
      showSqToast(
        context,
        sw ? 'Manenosiri hayafanani' : 'Passwords do not match',
        isError: true,
      );
      return;
    }

    final pin = _pin.trim();
    if (pin.isNotEmpty && !RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      showSqToast(
        context,
        sw ? 'PIN lazima iwe tarakimu 4 hadi 6' : 'Register PIN must be 4–6 digits',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      StaffMemberData savedMember;
      if (widget.existing == null) {
        savedMember = await store.addStaffMember(
          name: name,
          email: _email.trim(),
          phone: _phone.trim(),
          roleId: _roleId!,
          username: username,
          password: password,
          employeeNumber: _empNo.trim(),
          jobTitle: _jobTitle.trim(),
          department: _dept.trim(),
          status: _status,
        );
      } else {
        savedMember = await store.updateStaffMember(
          widget.existing!.copyWith(
            name: name,
            email: _email.trim(),
            phone: _phone.trim(),
            roleId: _roleId!,
            username: username,
            employeeNumber: _empNo.trim(),
            jobTitle: _jobTitle.trim(),
            department: _dept.trim(),
            status: _status,
          ),
          newPassword: password.isEmpty ? null : password,
        );
      }
      if (_clearPin) {
        await store.setStaffPin(savedMember.id, null);
      } else if (pin.isNotEmpty) {
        await store.setStaffPin(savedMember.id, pin);
      }
      if (!mounted) return;
      showSqToast(
        context,
        _isEdit
            ? (sw ? 'Mfanyakazi amesasishwa' : 'Team member updated')
            : (sw ? 'Mfanyakazi ameongezwa' : 'Team member added'),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final roles = store.staffRoles.isNotEmpty ? store.staffRoles : widget.roles;
    final hasExistingPin =
        widget.existing != null && store.hasStaffPin(widget.existing!.id);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: _isEdit
                ? (sw ? 'Hariri mfanyakazi' : 'Edit team member')
                : (sw ? 'Ongeza mfanyakazi' : 'Add team member'),
            subtitle: store.stores.length > 1 ? store.activeStoreName : null,
            actionLabel: _saving
                ? (sw ? 'Inahifadhi…' : 'Saving…')
                : (sw ? 'Hifadhi' : 'Save'),
            onAction: _saving ? null : _save,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        autofocus: !_isEdit,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: sw ? 'Jina kamili *' : 'Full name *',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        sw ? 'NAFASI' : 'ROLE',
                        style: SqText.sectionLabel,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: roles
                            .map(
                              (r) => SqFilterChip(
                                label: r.title,
                                selected: _roleId == r.id,
                                onTap: () => setState(() => _roleId = r.id),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        sw ? 'TAARIFA ZA KUINGIA' : 'SIGN-IN',
                        style: SqText.sectionLabel,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _usernameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: sw ? 'Jina la kuingia *' : 'Username *',
                          hintText: sw ? 'Herufi 5+' : 'At least 5 characters',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: _isEdit
                              ? (sw
                                  ? 'Nenosiri jipya (hiari)'
                                  : 'New password (optional)')
                              : (sw ? 'Nenosiri *' : 'Password *'),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                              color: SqColors.inkSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmCtrl,
                        obscureText: _obscure,
                        enableSuggestions: false,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Thibitisha nenosiri' : 'Confirm password',
                        ),
                      ),
                      ListenableBuilder(
                        listenable:
                            Listenable.merge([_passwordCtrl, _confirmCtrl]),
                        builder: (context, _) {
                          if (_passwordCtrl.text.isEmpty && _isEdit) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: SqPasswordStrengthIndicator(
                              password: _passwordCtrl.text,
                              confirmPassword: _confirmCtrl.text,
                              isSwahili: sw,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: SqColors.hairline),
                SqRow(
                  minHeight: 64,
                  leading: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Maelezo zaidi' : 'More details',
                  subtitle: _moreSummary(sw, hasExistingPin),
                  showChevron: true,
                  showDivider: false,
                  onTap: () => _openMoreDetails(hasExistingPin),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SqPrimaryPillButton(
                  label: _saving
                      ? (sw ? 'Inahifadhi…' : 'Saving…')
                      : _isEdit
                          ? (sw ? 'Hifadhi mabadiliko' : 'Save changes')
                          : (sw ? 'Hifadhi mfanyakazi' : 'Save member'),
                  onPressed: _saving ? null : _save,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated supporting screen for optional team member details:
/// Contact info, job title, employee #, department, status, and register PIN.
class SquareTeamMemberMoreScreen extends StatefulWidget {
  const SquareTeamMemberMoreScreen({
    super.key,
    required this.initial,
    required this.hasExistingPin,
  });

  final TeamMemberExtraDetails initial;
  final bool hasExistingPin;

  @override
  State<SquareTeamMemberMoreScreen> createState() =>
      _SquareTeamMemberMoreScreenState();
}

class _SquareTeamMemberMoreScreenState
    extends State<SquareTeamMemberMoreScreen> {
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _empNoCtrl;
  late final TextEditingController _deptCtrl;
  late final TextEditingController _pinCtrl;
  late StaffStatus _status;
  late bool _clearPin;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initial.phone);
    _emailCtrl = TextEditingController(text: widget.initial.email);
    _titleCtrl = TextEditingController(text: widget.initial.jobTitle);
    _empNoCtrl = TextEditingController(text: widget.initial.employeeNumber);
    _deptCtrl = TextEditingController(text: widget.initial.department);
    _pinCtrl = TextEditingController(text: widget.initial.pin);
    _status = widget.initial.status;
    _clearPin = widget.initial.clearPin;
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _titleCtrl.dispose();
    _empNoCtrl.dispose();
    _deptCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      TeamMemberExtraDetails(
        phone: _phoneCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        jobTitle: _titleCtrl.text.trim(),
        employeeNumber: _empNoCtrl.text.trim(),
        department: _deptCtrl.text.trim(),
        status: _status,
        pin: _pinCtrl.text.trim(),
        clearPin: _clearPin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Maelezo zaidi' : 'More details',
            useBack: true,
            actionLabel: sw ? 'Tayari' : 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SqSectionHeader(
                  title: sw ? 'MAWASILIANO NA KAZI' : 'CONTACT & JOB',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya simu' : 'Phone number',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: sw ? 'Barua pepe' : 'Email',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _titleCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Cheo (mf. Mhudumu)' : 'Job title (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _empNoCtrl,
                              decoration: InputDecoration(
                                labelText: sw ? 'Namba ya kazi' : 'Employee #',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _deptCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: sw ? 'Idara' : 'Department',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SqSectionHeader(
                  title: sw ? 'HALI NA PIN YA REJISTA' : 'STATUS & REGISTER PIN',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: StaffStatus.values
                            .map(
                              (st) => SqFilterChip(
                                label: st.localized(sw),
                                selected: _status == st,
                                onTap: () => setState(() => _status = st),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _pinCtrl,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        maxLength: 6,
                        onChanged: (_) {
                          if (_clearPin) setState(() => _clearPin = false);
                        },
                        decoration: InputDecoration(
                          counterText: '',
                          labelText: widget.hasExistingPin && !_clearPin
                              ? (sw
                                  ? 'PIN mpya (tayari imewekwa)'
                                  : 'New 4–6 digit PIN (currently set)')
                              : (sw
                                  ? 'PIN ya tarakimu 4–6 (hiari)'
                                  : '4–6 digit register PIN (optional)'),
                          suffixIcon: widget.hasExistingPin && !_clearPin
                              ? TextButton(
                                  onPressed: () => setState(() {
                                    _pinCtrl.clear();
                                    _clearPin = true;
                                  }),
                                  child: Text(
                                    sw ? 'Ondoa' : 'Clear',
                                    style: TextStyle(
                                      color: SqColors.negativeFg,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SqPrimaryPillButton(
                  label: sw ? 'Tumia maelezo' : 'Apply details',
                  onPressed: _done,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Text(label, style: SqText.rowSubtitle),
          ),
          Expanded(
            child: Text(value, style: SqText.rowTitle),
          ),
        ],
      ),
    );
  }
}

/// Read-only employee performance, shift history, sales & audit trail inspector
/// so Admins can monitor any cashier/employee without leaving the Admin UI.
class SquareStaffActivityScreen extends StatelessWidget {
  const SquareStaffActivityScreen({super.key, required this.member});

  final StaffMemberData member;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final role = store.staffRoleById(member.roleId);
    final permissions = role?.permissions ?? const <String>[];
    final targetName = member.name.trim().toLowerCase();

    final orders = store.orders
        .where((o) =>
            !o.isReversed && o.cashierName.trim().toLowerCase() == targetName)
        .toList();
    final salesTotal =
        orders.fold<double>(0, (sum, o) => sum + o.total);

    final shifts = store.registerShifts
        .where((s) =>
            s.openedBy.trim().toLowerCase() == targetName ||
            s.closedBy.trim().toLowerCase() == targetName)
        .toList();

    final logs = store.auditLogs
        .where((e) =>
            e.actorId == member.id ||
            e.actorName.trim().toLowerCase() == targetName)
        .take(25)
        .toList();

    final fmt = DateFormat('MMM d, HH:mm');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: member.name,
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: SqColors.surfaceSubtle,
                  child: Row(
                    children: [
                      SqAvatar(name: member.name, size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.name,
                              style: SqText.rowTitle.copyWith(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (role != null) role.title,
                                if (member.username.trim().isNotEmpty)
                                  '@${member.username.trim()}',
                              ].join(' · '),
                              style: SqText.rowSubtitle,
                            ),
                          ],
                        ),
                      ),
                      SqStatusPill(
                        label: member.status.localized(sw),
                        tone: member.isActive
                            ? SqTone.positive
                            : SqTone.neutral,
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: SqColors.divider),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ActivityStatBox(
                          label: sw ? 'MAUZO' : 'SALES',
                          value: formatMoney(salesTotal, currency),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActivityStatBox(
                          label: sw ? 'ODA' : 'ORDERS',
                          value: '${orders.length}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActivityStatBox(
                          label: sw ? 'ZAMU' : 'SHIFTS',
                          value: '${shifts.length}',
                        ),
                      ),
                    ],
                  ),
                ),
                SqSectionHeader(
                  title: sw ? 'RUHUSA ZA NAFASI' : 'ROLE PERMISSIONS',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: permissions.isEmpty
                      ? Text(
                          sw
                              ? 'Hakuna ruhusa za ziada zilizowekwa'
                              : 'No permissions assigned',
                          style: SqText.rowSubtitle,
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final perm in permissions)
                              SqStatusPill(label: perm),
                          ],
                        ),
                ),
                SqSectionHeader(
                  title: sw
                      ? 'ZAMU ZA REJISTA (${shifts.length})'
                      : 'REGISTER SHIFTS (${shifts.length})',
                  subtleBackground: true,
                ),
                if (shifts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      sw ? 'Hakuna zamu zilizorekodiwa' : 'No shifts recorded yet',
                      style: SqText.rowSubtitle,
                    ),
                  )
                else
                  for (final s in shifts.take(10))
                    SqRow(
                      minHeight: 58,
                      title: s.register,
                      subtitle:
                          '${fmt.format(s.openedAt.toLocal())}${s.closedAt != null ? ' – ${fmt.format(s.closedAt!.toLocal())}' : ''}',
                      trailing: SqStatusPill(
                        label: s.status.localized(sw),
                        tone: s.isOpen ? SqTone.positive : SqTone.neutral,
                      ),
                    ),
                SqSectionHeader(
                  title: sw
                      ? 'MAUZO YA MHUDUMU (${orders.length})'
                      : 'SALES PROCESSED (${orders.length})',
                  subtleBackground: true,
                ),
                if (orders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      sw
                          ? 'Hakuna mauzo yaliyokamilishwa bado'
                          : 'No completed sales yet',
                      style: SqText.rowSubtitle,
                    ),
                  )
                else
                  for (final CompletedOrder order in orders.take(20))
                    SqRow(
                      minHeight: 58,
                      title: order.id,
                      subtitle: '${order.date} · ${order.time} · ${order.paymentMethod}',
                      trailingText: formatMoney(order.total, currency),
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              SquareTransactionDetailScreen(order: order),
                        ),
                      ),
                    ),
                SqSectionHeader(
                  title: sw
                      ? 'KUMBUKUMBU ZA SHUGHULI (${logs.length})'
                      : 'RECENT ACTIVITY (${logs.length})',
                  subtleBackground: true,
                ),
                if (logs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      sw
                          ? 'Hakuna kumbukumbu za shughuli bado'
                          : 'No activity recorded yet',
                      style: SqText.rowSubtitle,
                    ),
                  )
                else
                  for (final entry in logs)
                    SqRow(
                      minHeight: 58,
                      title: entry.actionTitle(sw),
                      subtitle:
                          '${fmt.format(entry.timestamp.toLocal())} · ${entry.summary}',
                      subtitleMaxLines: 2,
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityStatBox extends StatelessWidget {
  const _ActivityStatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: SqColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(SqRadius.md),
        border: Border.all(color: SqColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: SqText.sectionLabel.copyWith(fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SqText.rowTitle.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
