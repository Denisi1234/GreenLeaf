import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_mapbox_map.dart';
import '../widgets/aza_ui.dart';
import 'discover_screen.dart';
import 'shop_storefront_screen.dart';

enum _StoreFilter { all, nearest, topRated, freeDelivery }

enum _StoreViewMode { list, grid, map }

/// Consumer Android Shops Directory with seamless List / Grid / Mapbox switching.
class StoresScreen extends StatefulWidget {
  const StoresScreen({super.key, this.openMapTrigger = 0});

  /// Incremented by the shell when the user taps a "Map" shortcut on Home.
  final int openMapTrigger;

  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _StoreViewMode _viewMode = _StoreViewMode.list;
  String _query = '';
  _StoreFilter _filter = _StoreFilter.all;

  @override
  void didUpdateWidget(covariant StoresScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openMapTrigger != oldWidget.openMapTrigger &&
        widget.openMapTrigger > 0) {
      setState(() => _viewMode = _StoreViewMode.map);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final q = _query.trim().toLowerCase();

    var shops = state.allShops.where((s) {
      if (q.isNotEmpty) {
        final hit = s.name.toLowerCase().contains(q) ||
            s.area.toLowerCase().contains(q) ||
            s.category.toLowerCase().contains(q);
        if (!hit) return false;
      }
      if (_filter == _StoreFilter.freeDelivery) {
        return s.freeDeliveryOverTzs != null;
      }
      return true;
    }).toList();

    if (_filter == _StoreFilter.nearest) {
      shops.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    } else if (_filter == _StoreFilter.topRated) {
      shops.sort((a, b) => b.rating.compareTo(a.rating));
    }

    final activeAddr = state.activeAddress;

    return ColoredBox(
      color: MarketplaceTheme.homeCanvas,
      child: Column(
        children: [
          Container(
            color: MarketplaceTheme.surface,
            child: Column(
              children: [
                AzaTopBar(
                  title: sw ? 'Maduka' : 'Shops',
                  subtitle: sw
                      ? 'Maduka ${shops.length} karibu · ${state.selectedArea.split(',').first}'
                      : '${shops.length} nearby in ${state.selectedArea.split(',').first}',
                  showDivider: false,
                  actions: [
                    AzaCircleButton(
                      icon: _viewMode == _StoreViewMode.map
                          ? Icons.map_rounded
                          : Icons.map_outlined,
                      backgroundColor: _viewMode == _StoreViewMode.map
                          ? MarketplaceTheme.positiveFg
                          : MarketplaceTheme.controlFill,
                      iconColor: _viewMode == _StoreViewMode.map
                          ? Colors.white
                          : MarketplaceTheme.ink,
                      tooltip: 'Mapbox shops map',
                      onTap: () => setState(() {
                        _viewMode = _viewMode == _StoreViewMode.map
                            ? _StoreViewMode.list
                            : _StoreViewMode.map;
                      }),
                    ),
                    const SizedBox(width: 8),
                    AzaCircleButton(
                      icon: _viewMode == _StoreViewMode.grid
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      tooltip: _viewMode == _StoreViewMode.grid
                          ? 'List view'
                          : 'Grid view',
                      onTap: () => setState(() {
                        _viewMode = _viewMode == _StoreViewMode.grid
                            ? _StoreViewMode.list
                            : _StoreViewMode.grid;
                      }),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: AzaSearchField(
                    controller: _searchCtrl,
                    pill: true,
                    hintText: sw
                        ? 'Tafuta duka au eneo...'
                        : 'Search shop name or area...',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    children: <(_StoreFilter, String)>[
                      (_StoreFilter.all, sw ? 'Yote' : 'All'),
                      (_StoreFilter.nearest, sw ? 'Karibu' : 'Nearest'),
                      (_StoreFilter.topRated, sw ? 'Bora Zaidi' : 'Top Rated'),
                      (
                        _StoreFilter.freeDelivery,
                        sw ? 'Usafiri Bure' : 'Free Delivery',
                      ),
                    ].map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: AzaFilterChip(
                          label: entry.$2,
                          selected: _filter == entry.$1,
                          onTap: () => setState(() => _filter = entry.$1),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: MarketplaceTheme.hairline),
              ],
            ),
          ),

          Expanded(
            child: shops.isEmpty
                ? Center(
                    child: Text(
                      sw
                          ? 'Hakuna maduka yanayolingana katika eneo hili.'
                          : 'No matching shops in this area.',
                      style: AzaText.rowSubtitle,
                    ),
                  )
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: switch (_viewMode) {
                      _StoreViewMode.map => AzaMapboxShopsMap(
                          key: const ValueKey<String>('shops-map'),
                          shops: shops,
                          userLocation: LatLng(
                            activeAddr.latitude,
                            activeAddr.longitude,
                          ),
                          itemCountForShop: (id) =>
                              state.listingsForShop(id).length,
                          onOpenShop: (shop) {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ShopStorefrontScreen(shop: shop),
                              ),
                            );
                          },
                        ),
                      _StoreViewMode.grid => RefreshIndicator(
                          key: const ValueKey<String>('shops-grid'),
                          color: MarketplaceTheme.positiveFg,
                          backgroundColor: MarketplaceTheme.surface,
                          onRefresh: () async {
                            HapticFeedback.lightImpact();
                            await state.refreshCatalog();
                          },
                          child: GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              mainAxisExtent: 224,
                            ),
                            itemCount: shops.length,
                            itemBuilder: (context, index) {
                              final shop = shops[index];
                              return AzaShopCard(
                                shop: shop,
                                itemCount:
                                    state.listingsForShop(shop.id).length,
                                isFavorite: state.isShopFavorite(shop.id),
                                onToggleFavorite: () =>
                                    state.toggleShopFavorite(shop.id),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ShopStorefrontScreen(shop: shop),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      _StoreViewMode.list => RefreshIndicator(
                          key: const ValueKey<String>('shops-list'),
                          color: MarketplaceTheme.positiveFg,
                          backgroundColor: MarketplaceTheme.surface,
                          onRefresh: () async {
                            HapticFeedback.lightImpact();
                            await state.refreshCatalog();
                          },
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                            itemCount: shops.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final shop = shops[index];
                              return AndroidShopListCard(
                                shop: shop,
                                itemCount:
                                    state.listingsForShop(shop.id).length,
                                isFavorite: state.isShopFavorite(shop.id),
                                onToggleFavorite: () =>
                                    state.toggleShopFavorite(shop.id),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ShopStorefrontScreen(shop: shop),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
