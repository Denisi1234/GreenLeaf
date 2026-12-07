import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/store_models.dart';
import '../core/square_core.dart';

/// Brand-new 100% Square POS Mobile Locations / Branches screen.
/// Replaces legacy StoresPage & StoreFormPage.
class SquareLocationsScreen extends StatelessWidget {
  const SquareLocationsScreen({super.key});

  Future<void> _openForm(
    BuildContext context,
    PosLocalStore store, [
    Store? existing,
  ]) async {
    final sw = store.languageCode == 'sw';
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final contactCtrl = TextEditingController(text: existing?.contact ?? '');

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [nameCtrl, addrCtrl, contactCtrl],
        builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: existing == null
                    ? (sw ? 'Ongeza tawi' : 'Add location')
                    : (sw ? 'Hariri tawi' : 'Edit location'),
                actionLabel: sw ? 'Hifadhi' : 'Save',
                onAction: () => Navigator.of(ctx).pop(true),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: sw ? 'Jina la duka *' : 'Location name *',
                        hintText: sw
                            ? 'mf. Tawi Kuu, Duka la Mjini'
                            : 'e.g. Main Branch',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: addrCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: sw ? 'Anwani / Eneo' : 'Address',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: contactCtrl,
                      decoration: InputDecoration(
                        labelText: sw ? 'Mawasiliano' : 'Phone or email',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );

    final name = nameCtrl.text.trim();
    final address = addrCtrl.text.trim();
    final contact = contactCtrl.text.trim();

    if (ok != true || name.isEmpty || !context.mounted) return;
    try {
      if (existing == null) {
        await store.createStore(
          name: name,
          address: address,
          contact: contact,
        );
      } else {
        await store.saveStore(
          existing.copyWith(
            name: name,
            address: address,
            contact: contact,
          ),
        );
      }
      if (context.mounted) {
        showSqToast(
          context,
          existing == null
              ? (sw ? 'Tawi limeongezwa' : 'Location added')
              : (sw ? 'Tawi limesasishwa' : 'Location updated'),
        );
      }
    } catch (e) {
      if (context.mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openLocationActions(
    BuildContext context,
    PosLocalStore store,
    Store item,
    bool isActive,
    bool canDelete,
  ) async {
    final sw = store.languageCode == 'sw';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(
              title: item.name.trim().isEmpty ? item.id : item.name.trim(),
              subtitle: isActive ? (sw ? 'Inatumika sasa' : 'Active') : null,
            ),
            if (!isActive)
              SqRow(
                leading: Icon(Icons.swap_horiz_rounded,
                    size: 20, color: SqColors.ink),
                title: sw ? 'Hamia kwenye tawi hili' : 'Switch to this location',
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await store.switchStore(item.id);
                  if (context.mounted) {
                    showSqToast(
                      context,
                      sw
                          ? 'Umehamia ${item.name}'
                          : 'Switched to ${item.name}',
                    );
                  }
                },
              ),
            SqRow(
              leading: Icon(Icons.edit_outlined,
                  size: 20, color: SqColors.ink),
              title: sw ? 'Hariri taarifa' : 'Edit details',
              showDivider: canDelete && !isActive,
              onTap: () {
                Navigator.of(ctx).pop();
                _openForm(context, store, item);
              },
            ),
            if (canDelete && !isActive)
              SqRow(
                leading: Icon(Icons.delete_outline_rounded,
                    size: 20, color: SqColors.negativeFg),
                title: sw ? 'Futa tawi' : 'Delete location',
                titleColor: SqColors.negativeFg,
                showDivider: false,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await store.deleteStore(item.id);
                  if (context.mounted) {
                    showSqToast(
                      context,
                      sw ? 'Tawi limeondolewa' : 'Location removed',
                    );
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final stores = store.stores;
    final activeId = store.activeStoreId;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Maduka / Matawi' : 'Locations',
            showBack: true,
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
                  onPressed: () => _openForm(context, store),
                  child: Text(
                    sw ? 'Ongeza' : 'Add location',
                    style: SqText.label.copyWith(color: SqColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
          SqSectionHeader(
            title: sw
                ? 'MATAWI YOTE (${stores.length})'
                : 'ALL LOCATIONS (${stores.length})',
            subtleBackground: true,
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 28),
              itemCount: stores.length,
              itemBuilder: (context, index) {
                final item = stores[index];
                final active = item.id == activeId;
                final canDelete =
                    item.id != 'store-default' && stores.length > 1;
                final sub = [
                  if (item.address.trim().isNotEmpty) item.address.trim(),
                  if (item.contact.trim().isNotEmpty) item.contact.trim(),
                ].join(' · ');

                return SqRow(
                  minHeight: 66,
                  leading: Icon(
                    SqIcons.store,
                    size: 22,
                    color: active ? SqColors.ink : SqColors.inkSecondary,
                  ),
                  title: item.name.trim().isEmpty ? item.id : item.name.trim(),
                  subtitle: sub.isEmpty ? null : sub,
                  trailing: active
                      ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                      : null,
                  showChevron: true,
                  onTap: () => _openLocationActions(
                    context,
                    store,
                    item,
                    active,
                    canDelete,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
