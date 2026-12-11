import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/network/api_error.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../about/presentation/state_placeholder_screens.dart';
import '../../auth/data/auth_providers.dart';
import '../../points/data/points_providers.dart';
import '../../points/domain/assembly_point.dart';
import '../data/hazard_layer_provider.dart';
import '../data/location_service.dart';
import '../domain/wms_hazard_layer.dart';
import 'hazard_layer_panel.dart';
import 'osm_map_widget.dart';

enum MapStatusFilter { all, verified, community }

/// Layar Peta Evakuasi (`02-Peta-Evakuasi` & `Web-02-Peta-Evakuasi`).
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final MapController _mapController = MapController();
  MapStatusFilter _statusFilter = MapStatusFilter.all;
  bool _disabilityOnly = false;
  String? _selectedPointId;
  bool _dismissedLocationBanner = false;
  bool _showDesktopHazardPanel = false;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  List<AssemblyPoint> _applyFilters(List<AssemblyPoint> points) {
    return points.where((point) {
      if (_statusFilter == MapStatusFilter.verified &&
          point.status != AssemblyPointStatus.verified) {
        return false;
      }
      if (_statusFilter == MapStatusFilter.community &&
          point.status != AssemblyPointStatus.community) {
        return false;
      }
      if (_disabilityOnly && !point.isDisabilityAccessible) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  AssemblyPoint? _resolveSelected(List<AssemblyPoint> filtered) {
    if (filtered.isEmpty) return null;
    if (_selectedPointId == null) return null;
    for (final p in filtered) {
      if (p.id == _selectedPointId) return p;
    }
    return null;
  }

  Future<void> _onLocateMe() async {
    setState(() => _dismissedLocationBanner = false);
    await ref.read(userLocationProvider.notifier).requestLocation();
    final pos = ref.read(userLocationProvider).position;
    if (pos != null && mounted) {
      try {
        _mapController.move(pos, 14.0);
      } catch (_) {}
    }
  }

  void _onProposePoint() {
    final auth = ref.read(authSessionProvider);
    if (!auth.canSubmitCommunityData) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masuk terlebih dahulu untuk mengusulkan titik kumpul.'),
        ),
      );
      context.push(AppRoutes.auth);
      return;
    }
    context.push(AppRoutes.pointNew);
  }

  @override
  Widget build(BuildContext context) {
    final pointsAsync = ref.watch(assemblyPointsProvider);
    final locationState = ref.watch(userLocationProvider);
    final hazardState = ref.watch(hazardLayerControllerProvider);
    final hazardLayers = ref.watch(magmaWmsLayersProvider);
    final isWide =
        MediaQuery.sizeOf(context).width >= AppBreakpoints.webDesktop;

    WmsHazardLayer? activeWmsLayer;
    if (hazardState.isLayerRenderActive) {
      for (final layer in hazardLayers) {
        if (layer.layerName == hazardState.selectedLayerName) {
          activeWmsLayer = layer;
          break;
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Peta Evakuasi'),
        actions: [
          IconButton(
            tooltip: 'Lokasi Saya',
            onPressed: locationState.isLoading ? null : _onLocateMe,
            icon: locationState.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.s2),
            child: FilledButton.icon(
              onPressed: _onProposePoint,
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: const Text('Usulkan Titik'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.s3,
              AppSpacing.s2,
              AppSpacing.s3,
              AppSpacing.s1,
            ),
            child: DisclaimerBanner(compact: true),
          ),
          if (!_dismissedLocationBanner &&
              locationState.message != null &&
              locationState.status != LocationPermissionStatus.granted)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s3,
                vertical: AppSpacing.s1,
              ),
              child: _LocationPermissionBanner(
                state: locationState,
                onOpenSettings: () =>
                    ref.read(userLocationProvider.notifier).openSettings(),
                onRetry: _onLocateMe,
                onDismiss: () => setState(() => _dismissedLocationBanner = true),
              ),
            ),
          _FilterBar(
            statusFilter: _statusFilter,
            disabilityOnly: _disabilityOnly,
            onStatusChanged: (val) => setState(() => _statusFilter = val),
            onDisabilityChanged: (val) => setState(() => _disabilityOnly = val),
          ),
          Expanded(
            child: pointsAsync.when(
              loading: () => const SingleChildScrollView(
                padding: EdgeInsets.all(AppSpacing.s4),
                child: LoadingStateView(),
              ),
              error: (err, _) {
                final apiErr = ApiException.fromError(err);
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: ErrorStateView(
                    message: apiErr.userFriendlyMessage,
                    onRetry: () => ref.invalidate(assemblyPointsProvider),
                  ),
                );
              },
              data: (result) {
                final points = result.items;
                final filtered = _applyFilters(points);
                final selected = _resolveSelected(filtered);

                if (points.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.s4),
                      child: EmptyStateView(
                        title: 'Belum ada titik kumpul',
                        subtitle:
                            'Belum ada titik kumpul tersedia di wilayah ini. Anda dapat mengusulkan titik baru.',
                        onRetry: () => ref.invalidate(assemblyPointsProvider),
                        onSecondaryAction: _onProposePoint,
                        secondaryLabel: 'Usulkan Titik',
                      ),
                    ),
                  );
                }

                final mapPane = _MapPane(
                  mapController: _mapController,
                  points: filtered,
                  selected: selected,
                  userPosition: locationState.position,
                  result: result,
                  activeWmsLayer: activeWmsLayer,
                  wmsOpacity: hazardState.opacity,
                  wmsErrorMessage: hazardState.errorMessage,
                  onOpenHazardLayers: () {
                    if (isWide) {
                      setState(
                        () =>
                            _showDesktopHazardPanel = !_showDesktopHazardPanel,
                      );
                    } else {
                      showHazardLayerBottomSheet(context);
                    }
                  },
                  onDismissWmsError: () => ref
                      .read(hazardLayerControllerProvider.notifier)
                      .dismissError(),
                  onWmsTileError: activeWmsLayer == null
                      ? null
                      : () => ref
                          .read(hazardLayerControllerProvider.notifier)
                          .reportTileLoadFailure(activeWmsLayer!),
                  onRetry: () => ref.invalidate(assemblyPointsProvider),
                  onSelectPoint: (point) {
                    setState(() => _selectedPointId = point.id);
                    try {
                      _mapController.move(
                        LatLng(point.lat, point.lng),
                        14.0,
                      );
                    } catch (_) {}
                  },
                  onClearSelection: () =>
                      setState(() => _selectedPointId = null),
                );

                if (!isWide) {
                  return Stack(
                    children: [
                      mapPane,
                      if (filtered.isEmpty)
                        Center(
                          child: Card(
                            margin: const EdgeInsets.all(AppSpacing.s4),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.s4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Tidak ada titik yang cocok dengan filter.',
                                  ),
                                  const SizedBox(height: AppSpacing.s2),
                                  TextButton(
                                    onPressed: () => setState(() {
                                      _statusFilter = MapStatusFilter.all;
                                      _disabilityOnly = false;
                                    }),
                                    child: const Text('Reset Filter'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (selected != null)
                        Positioned(
                          left: AppSpacing.s3,
                          right: AppSpacing.s3,
                          bottom: AppSpacing.s3,
                          child: _PointBottomSheetCard(
                            point: selected,
                            onClose: () =>
                                setState(() => _selectedPointId = null),
                            onOpenDetail: () => context.push(
                              AppRoutes.pointDetailPath(selected.id),
                            ),
                            onOpenRoute: () => context.push(
                              '${AppRoutes.pointDetailPath(selected.id)}?focus=route',
                            ),
                          ),
                        ),
                    ],
                  );
                }

                return Row(
                  children: [
                    SizedBox(
                      width: 360,
                      child: _DesktopPointsSidebar(
                        points: filtered,
                        selectedId: selected?.id,
                        onSelect: (p) {
                          setState(() => _selectedPointId = p.id);
                          try {
                            _mapController.move(LatLng(p.lat, p.lng), 14.0);
                          } catch (_) {}
                        },
                        onResetFilter: () => setState(() {
                          _statusFilter = MapStatusFilter.all;
                          _disabilityOnly = false;
                        }),
                        onOpenDetail: (p) =>
                            context.push(AppRoutes.pointDetailPath(p.id)),
                        onOpenRoute: (p) => context.push(
                          '${AppRoutes.pointDetailPath(p.id)}?focus=route',
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Stack(
                        children: [
                          mapPane,
                          if (selected != null)
                            Positioned(
                              left: AppSpacing.s4,
                              bottom: AppSpacing.s4,
                              width: 380,
                              child: _PointBottomSheetCard(
                                point: selected,
                                onClose: () =>
                                    setState(() => _selectedPointId = null),
                                onOpenDetail: () => context.push(
                                  AppRoutes.pointDetailPath(selected.id),
                                ),
                                onOpenRoute: () => context.push(
                                  '${AppRoutes.pointDetailPath(selected.id)}?focus=route',
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_showDesktopHazardPanel) ...[
                      const VerticalDivider(width: 1),
                      SizedBox(
                        width: 340,
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          child: HazardLayerPanel(
                            onClose: () => setState(
                              () => _showDesktopHazardPanel = false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.statusFilter,
    required this.disabilityOnly,
    required this.onStatusChanged,
    required this.onDisabilityChanged,
  });

  final MapStatusFilter statusFilter;
  final bool disabilityOnly;
  final ValueChanged<MapStatusFilter> onStatusChanged;
  final ValueChanged<bool> onDisabilityChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s3,
        vertical: AppSpacing.s1,
      ),
      child: Row(
        children: [
          FilterChip(
            label: const Text('Semua'),
            selected: statusFilter == MapStatusFilter.all,
            onSelected: (_) => onStatusChanged(MapStatusFilter.all),
          ),
          const SizedBox(width: AppSpacing.s2),
          FilterChip(
            avatar: const Icon(Icons.verified_user_outlined, size: 16),
            label: const Text('Terverifikasi Relawan'),
            selected: statusFilter == MapStatusFilter.verified,
            onSelected: (_) => onStatusChanged(MapStatusFilter.verified),
          ),
          const SizedBox(width: AppSpacing.s2),
          FilterChip(
            avatar: const Icon(Icons.schedule, size: 16),
            label: const Text('Usulan Komunitas'),
            selected: statusFilter == MapStatusFilter.community,
            onSelected: (_) => onStatusChanged(MapStatusFilter.community),
          ),
          const SizedBox(width: AppSpacing.s2),
          FilterChip(
            avatar: const Icon(Icons.accessible, size: 16),
            label: const Text('Akses Disabilitas'),
            selected: disabilityOnly,
            onSelected: onDisabilityChanged,
          ),
        ],
      ),
    );
  }
}

class _LocationPermissionBanner extends StatelessWidget {
  const _LocationPermissionBanner({
    required this.state,
    required this.onOpenSettings,
    required this.onRetry,
    required this.onDismiss,
  });

  final LocationState state;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        child: Row(
          children: [
            Icon(Icons.location_off_outlined, color: scheme.onSecondaryContainer),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                state.message ?? '',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
              ),
            ),
            if (state.needsSettings)
              TextButton(
                onPressed: onOpenSettings,
                child: const Text('Pengaturan'),
              )
            else
              TextButton(
                onPressed: onRetry,
                child: const Text('Coba Lagi'),
              ),
            IconButton(
              tooltip: 'Tutup',
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPane extends StatelessWidget {
  const _MapPane({
    required this.mapController,
    required this.points,
    required this.selected,
    required this.userPosition,
    required this.result,
    required this.wmsOpacity,
    required this.onOpenHazardLayers,
    required this.onDismissWmsError,
    required this.onRetry,
    required this.onSelectPoint,
    required this.onClearSelection,
    this.activeWmsLayer,
    this.wmsErrorMessage,
    this.onWmsTileError,
  });

  final MapController mapController;
  final List<AssemblyPoint> points;
  final AssemblyPoint? selected;
  final LatLng? userPosition;
  final AssemblyPointListResult result;
  final WmsHazardLayer? activeWmsLayer;
  final double wmsOpacity;
  final String? wmsErrorMessage;
  final VoidCallback onOpenHazardLayers;
  final VoidCallback onDismissWmsError;
  final VoidCallback? onWmsTileError;
  final VoidCallback onRetry;
  final ValueChanged<AssemblyPoint> onSelectPoint;
  final VoidCallback onClearSelection;

  @override
  Widget build(BuildContext context) {
    final center = userPosition ??
        (points.isNotEmpty
            ? LatLng(points.first.lat, points.first.lng)
            : kDefaultMapCenter);

    final markers = <Marker>[
      if (userPosition != null)
        Marker(
          point: userPosition!,
          width: 28,
          height: 28,
          child: const UserLocationMarker(),
        ),
      for (final point in points)
        Marker(
          point: LatLng(point.lat, point.lng),
          width: AppSpacing.minTouchTarget,
          height: AppSpacing.minTouchTarget,
          child: PointMapMarker(
            point: point,
            selected: selected?.id == point.id,
            onTap: () => onSelectPoint(point),
          ),
        ),
    ];

    return Stack(
      children: [
        OsmMapCanvas(
          mapController: mapController,
          initialCenter: center,
          markers: markers,
          activeWmsLayer: activeWmsLayer,
          wmsOpacity: wmsOpacity,
          onWmsTileError: onWmsTileError,
          onTap: (_, _) => onClearSelection(),
        ),
        Positioned(
          top: AppSpacing.s2,
          left: AppSpacing.s2,
          right: AppSpacing.s2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (result.isFromCache)
                OfflineCacheBanner(
                  freshness: result.clientFreshness,
                  lastFetchedLabel: result.fetchedAt != null
                      ? _formatTime(result.fetchedAt!)
                      : 'Cache lokal',
                  onRetry: onRetry,
                ),
              if (wmsErrorMessage != null) ...[
                if (result.isFromCache) const SizedBox(height: AppSpacing.s2),
                Material(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s3,
                      vertical: AppSpacing.s2,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.layers_clear_outlined,
                          size: 18,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: AppSpacing.s2),
                        Expanded(
                          child: Text(
                            wmsErrorMessage!,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup pesan lapisan bahaya',
                          onPressed: onDismissWmsError,
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          top: wmsErrorMessage != null || result.isFromCache
              ? AppSpacing.s12
              : AppSpacing.s2,
          right: AppSpacing.s2,
          child: FilledButton.tonalIcon(
            onPressed: onOpenHazardLayers,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppSpacing.minTouchTarget),
              backgroundColor: activeWmsLayer != null
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Theme.of(context)
                      .colorScheme
                      .surface
                      .withValues(alpha: 0.94),
            ),
            icon: const Icon(
              Icons.layers_outlined,
              size: 18,
              semanticLabel: 'Lapisan Bahaya',
            ),
            label: const Text('Lapisan Bahaya'),
          ),
        ),
      ],
    );
  }
}

class _PointBottomSheetCard extends StatelessWidget {
  const _PointBottomSheetCard({
    required this.point,
    required this.onClose,
    required this.onOpenDetail,
    required this.onOpenRoute,
  });

  final AssemblyPoint point;
  final VoidCallback onClose;
  final VoidCallback onOpenDetail;
  final VoidCallback onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PointStatusChip(status: point.status),
                      const SizedBox(height: AppSpacing.s2),
                      Text(point.name, style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        '${point.category} • Kapasitas ${point.capacity} orang',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup detail',
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s1,
              children: [
                if (point.distanceKm != null)
                  _FacilityTag(
                    icon: Icons.near_me_outlined,
                    label: '${point.distanceKm!.toStringAsFixed(1)} km',
                  ),
                if (point.hasWater)
                  const _FacilityTag(
                    icon: Icons.water_drop_outlined,
                    label: 'Air Bersih',
                  ),
                if (point.hasSanitation)
                  const _FacilityTag(
                    icon: Icons.wc_outlined,
                    label: 'MCK',
                  ),
                if (point.isDisabilityAccessible)
                  const _FacilityTag(
                    icon: Icons.accessible,
                    label: 'Ramah Disabilitas',
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s3),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenRoute,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.minTouchTarget,
                      ),
                    ),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Rute'),
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenDetail,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.minTouchTarget,
                      ),
                    ),
                    icon: const Icon(Icons.info_outline),
                    label: const Text('Detail'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilityTag extends StatelessWidget {
  const _FacilityTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s2,
          vertical: AppSpacing.s1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: scheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.s1),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

class _DesktopPointsSidebar extends StatelessWidget {
  const _DesktopPointsSidebar({
    required this.points,
    required this.selectedId,
    required this.onSelect,
    required this.onResetFilter,
    required this.onOpenDetail,
    required this.onOpenRoute,
  });

  final List<AssemblyPoint> points;
  final String? selectedId;
  final ValueChanged<AssemblyPoint> onSelect;
  final VoidCallback onResetFilter;
  final ValueChanged<AssemblyPoint> onOpenDetail;
  final ValueChanged<AssemblyPoint> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: EmptyStateView(
          title: 'Tidak ada titik cocok',
          subtitle: 'Ubah atau reset filter untuk melihat semua titik kumpul.',
          onSecondaryAction: onResetFilter,
          secondaryLabel: 'Reset Filter',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.s3),
      itemCount: points.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s2),
      itemBuilder: (context, index) {
        final point = points[index];
        final isSelected = point.id == selectedId;
        return Card(
          elevation: isSelected ? 3 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => onSelect(point),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PointStatusChip(status: point.status),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    point.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.s1),
                  Text(
                    '${point.category} • Kapasitas ${point.capacity}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => onOpenRoute(point),
                        icon: const Icon(Icons.directions_outlined, size: 16),
                        label: const Text('Rute'),
                      ),
                      const SizedBox(width: AppSpacing.s1),
                      TextButton(
                        onPressed: () => onOpenDetail(point),
                        child: const Text('Lihat Detail'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

String _formatTime(DateTime dt) {
  final local = dt.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month}/${local.year} $hh:$mm';
}
