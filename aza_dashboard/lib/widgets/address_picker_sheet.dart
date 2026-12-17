import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../screens/map_location_picker_screen.dart';
import '../services/location_service.dart';
import '../services/mapbox_service.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import 'aza_ui.dart';

Future<void> showAddressPickerSheet(BuildContext context) {
  return showAzaModalSheet<void>(
    context: context,
    builder: (ctx) => const _AddressPickerSheet(),
  );
}

class _AddressPickerSheet extends StatefulWidget {
  const _AddressPickerSheet();

  @override
  State<_AddressPickerSheet> createState() => _AddressPickerSheetState();
}

class _AddressPickerSheetState extends State<_AddressPickerSheet> {
  bool _addingNew = false;
  bool _locating = false;
  final TextEditingController _labelCtrl = TextEditingController(text: 'Home');
  final TextEditingController _areaCtrl = TextEditingController();
  final TextEditingController _streetCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  double? _pickedLat;
  double? _pickedLng;

  Future<void> _useCurrentLocation(MarketplaceState state) async {
    if (_locating) return;
    setState(() => _locating = true);
    final res = await LocationService().detectCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (res.ok && res.location != null) {
      final loc = res.location!;
      state.setLiveGpsLocation(
        latitude: loc.latitude,
        longitude: loc.longitude,
        area: loc.area,
        street: loc.street,
      );
      Navigator.of(context).pop();
      showAzaToast(context, 'Location set to ${loc.area.split(',').first}');
    } else if (res.errorMessage != null) {
      showAzaToast(context, res.errorMessage!, isError: true);
    }
  }

  Future<void> _pickOnMap(
    MarketplaceState state, {
    required bool fillNewAddressForm,
  }) async {
    final active = state.activeAddress;
    final picked = await Navigator.of(context).push<MapboxPlace>(
      MaterialPageRoute<MapboxPlace>(
        builder: (_) => MapLocationPickerScreen(
          initialPoint: LatLng(
            _pickedLat ?? active.latitude,
            _pickedLng ?? active.longitude,
          ),
          isSwahili: state.isSwahili,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (fillNewAddressForm) {
      setState(() {
        _pickedLat = picked.latitude;
        _pickedLng = picked.longitude;
        _areaCtrl.text = picked.area;
        if (_streetCtrl.text.trim().isEmpty) {
          _streetCtrl.text = picked.street;
        }
      });
    } else {
      state.setLiveGpsLocation(
        latitude: picked.latitude,
        longitude: picked.longitude,
        area: picked.area,
        street: picked.street,
      );
      Navigator.of(context).pop();
      showAzaToast(context, 'Location set to ${picked.area.split(',').first}');
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _areaCtrl.dispose();
    _streetCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final active = state.activeAddress;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AzaModalHeader(
                title: _addingNew
                    ? (sw ? 'Ongeza anwani' : 'Add delivery address')
                    : (sw ? 'Eneo lako' : 'Your location'),
                useBack: _addingNew,
                onClose: _addingNew
                    ? () => setState(() => _addingNew = false)
                    : null,
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_addingNew) ...[
                        AzaRow(
                          leading: _locating
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: MarketplaceTheme.ink,
                                  ),
                                )
                              : const Icon(
                                  Icons.my_location_rounded,
                                  size: 20,
                                  color: MarketplaceTheme.ink,
                                ),
                          title: _locating
                              ? (sw
                                  ? 'Inatambua eneo lako...'
                                  : 'Detecting your location...')
                              : (sw
                                  ? 'Tumia eneo langu la sasa'
                                  : 'Use current location'),
                          subtitle: sw
                              ? 'Ruhusu GPS kugundua maduka yaliyo karibu'
                              : 'Detect live GPS to discover nearby shops',
                          onTap: _locating
                              ? null
                              : () => _useCurrentLocation(state),
                        ),
                        AzaRow(
                          leading: const Icon(
                            Icons.map_outlined,
                            size: 20,
                            color: MarketplaceTheme.ink,
                          ),
                          title: sw
                              ? 'Chagua eneo kwenye ramani'
                              : 'Pick location on map',
                          subtitle: sw
                              ? 'Tafuta mji au weka alama popote kwenye ramani'
                              : 'Search any city or drop a pin anywhere on the map',
                          showChevron: true,
                          showDivider: false,
                          onTap: () => _pickOnMap(
                            state,
                            fillNewAddressForm: false,
                          ),
                        ),
                        const AzaSectionHeader(
                          title: 'SAVED ADDRESSES',
                          subtleBackground: true,
                        ),
                        ...state.savedAddresses.map((addr) {
                          final isSelected = addr.id == active.id;
                          return AzaRow(
                            leading: Icon(
                              addr.label.toLowerCase() == 'home'
                                  ? Icons.home_outlined
                                  : Icons.location_on_outlined,
                              size: 20,
                              color: MarketplaceTheme.ink,
                            ),
                            title: '${addr.label} · ${addr.street}',
                            subtitle: addr.instructions.isNotEmpty
                                ? '${addr.area} · ${addr.instructions}'
                                : addr.area,
                            trailing: Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 20,
                              color: isSelected
                                  ? MarketplaceTheme.primary
                                  : MarketplaceTheme.borderStrong,
                            ),
                            onTap: () {
                              state.selectAddress(addr);
                              Navigator.of(context).pop();
                            },
                          );
                        }),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: AzaOutlinedActionButton(
                            icon: Icons.add_location_alt_outlined,
                            label: sw
                                ? 'Hifadhi anwani mpya'
                                : 'Save a new address',
                            onPressed: () {
                              _areaCtrl.text = active.area;
                              setState(() => _addingNew = true);
                            },
                          ),
                        ),
                      ] else ...[
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AzaOutlinedActionButton(
                                icon: Icons.map_outlined,
                                label: _pickedLat != null
                                    ? (sw
                                        ? 'Badili alama kwenye ramani'
                                        : 'Update pin on map')
                                    : (sw
                                        ? 'Chagua alama kwenye ramani'
                                        : 'Pin exact location on map'),
                                onPressed: () => _pickOnMap(
                                  state,
                                  fillNewAddressForm: true,
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: _labelCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Lebo (Nyumbani, Kazini...)'
                                      : 'Label (Home, Work...)',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _areaCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Eneo / Mji'
                                      : 'Area / City',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _streetCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Mtaa / Nyumba / Jengo'
                                      : 'Street / House / Building',
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _notesCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Maelekezo ya dereva (hiari)'
                                      : 'Courier instructions (optional)',
                                ),
                              ),
                              const SizedBox(height: 18),
                              AzaPrimaryPillButton(
                                label: sw ? 'Hifadhi anwani' : 'Save address',
                                onPressed: () {
                                  if (_streetCtrl.text.trim().isEmpty) return;
                                  state.addAddress(
                                    label: _labelCtrl.text.trim().isEmpty
                                        ? 'Address'
                                        : _labelCtrl.text.trim(),
                                    area: _areaCtrl.text.trim().isEmpty
                                        ? state.selectedArea
                                        : _areaCtrl.text.trim(),
                                    street: _streetCtrl.text.trim(),
                                    instructions: _notesCtrl.text.trim(),
                                    latitude: _pickedLat,
                                    longitude: _pickedLng,
                                  );
                                  Navigator.of(context).pop();
                                  showAzaToast(
                                    context,
                                    sw ? 'Anwani imehifadhiwa' : 'Address saved',
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
