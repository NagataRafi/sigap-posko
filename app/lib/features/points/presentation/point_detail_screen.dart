import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/network/api_error.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../about/presentation/state_placeholder_screens.dart';
import '../../auth/data/auth_providers.dart';
import '../../map/data/location_service.dart';
import '../../map/presentation/osm_map_widget.dart';
import '../data/points_providers.dart';
import '../domain/assembly_point.dart';

/// Layar Detail Titik Kumpul & Rute (`03-Detail-Titik-Rute`).
class PointDetailScreen extends ConsumerStatefulWidget {
  const PointDetailScreen({
    required this.pointId,
    this.focusRoute = false,
    super.key,
  });

  final String pointId;
  final bool focusRoute;

  @override
  ConsumerState<PointDetailScreen> createState() => _PointDetailScreenState();
}

class _PointDetailScreenState extends ConsumerState<PointDetailScreen> {
  String _travelMode = 'foot';
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _routeSectionKey = GlobalKey();
  bool _didAutoFocusRoute = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToRouteSection() {
    final targetContext = _routeSectionKey.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Future<void> _openReportDialog(AssemblyPoint point) async {
    final auth = ref.read(authSessionProvider);
    if (!auth.canSubmitCommunityData) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masuk terlebih dahulu untuk melaporkan kondisi titik.'),
        ),
      );
      context.push(AppRoutes.auth);
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => _ReportPointDialog(point: point),
    );
    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan kondisi titik berhasil dikirim ke relawan.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(pointDetailProvider(widget.pointId));
    final locationState = ref.watch(userLocationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Titik Kumpul'),
      ),
      body: detailAsync.when(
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
              onRetry: () => ref.invalidate(pointDetailProvider(widget.pointId)),
            ),
          );
        },
        data: (point) {
          if (point == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: EmptyStateView(
                  title: 'Titik kumpul tidak ditemukan',
                  subtitle: 'Titik dengan ID "${widget.pointId}" tidak tersedia.',
                  onSecondaryAction: () => context.go(AppRoutes.map),
                  secondaryLabel: 'Kembali ke Peta',
                ),
              ),
            );
          }

          final origin = locationState.position ?? kDefaultMapCenter;
          final routeKey = (
            pointId: point.id,
            fromLat: origin.latitude,
            fromLng: origin.longitude,
            toLat: point.lat,
            toLng: point.lng,
            mode: _travelMode,
          );
          final routeAsync = ref.watch(evacuationRouteProvider(routeKey));

          if (widget.focusRoute && !_didAutoFocusRoute) {
            _didAutoFocusRoute = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _scrollToRouteSection();
            });
          }

          return SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const DisclaimerBanner(compact: true),
                    const SizedBox(height: AppSpacing.s3),
                    if (point.isFromCache) ...[
                      OfflineCacheBanner(
                        freshness: point.clientFreshness,
                        lastFetchedLabel: point.fetchedAt != null
                            ? _formatTime(point.fetchedAt!)
                            : 'Cache lokal',
                        onRetry: () =>
                            ref.invalidate(pointDetailProvider(widget.pointId)),
                      ),
                      const SizedBox(height: AppSpacing.s3),
                    ],
                    _HeaderCard(
                      point: point,
                      onOpenRoute: _scrollToRouteSection,
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    _FacilitiesCard(point: point),
                    const SizedBox(height: AppSpacing.s4),
                    _RouteSectionCard(
                      key: _routeSectionKey,
                      point: point,
                      origin: origin,
                      travelMode: _travelMode,
                      onModeChanged: (mode) =>
                          setState(() => _travelMode = mode),
                      routeAsync: routeAsync,
                      onRetryRoute: () =>
                          ref.invalidate(evacuationRouteProvider(routeKey)),
                      onUseMyLocation: () => ref
                          .read(userLocationProvider.notifier)
                          .requestLocation(),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    if (point.photos.isNotEmpty) ...[
                      _PhotosCard(photos: point.photos),
                      const SizedBox(height: AppSpacing.s4),
                    ],
                    OutlinedButton.icon(
                      onPressed: () => _openReportDialog(point),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(
                          AppSpacing.minTouchTarget,
                        ),
                      ),
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Lapor Kondisi Titik'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.point,
    required this.onOpenRoute,
  });

  final AssemblyPoint point;
  final VoidCallback onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PointStatusChip(status: point.status, showFullLabel: true),
                FreshnessBadge(freshness: point.clientFreshness),
              ],
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(point.name, style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.s1),
            Text(
              '${point.category} • Wilayah ${point.regionName ?? '-'}',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (point.address != null && point.address!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.place_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.s1),
                  Expanded(
                    child: Text(point.address!, style: textTheme.bodyMedium),
                  ),
                ],
              ),
            ],
            if (point.description != null && point.description!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s2),
              Text(point.description!, style: textTheme.bodyMedium),
            ],
            if (point.fetchedAt != null) ...[
              const SizedBox(height: AppSpacing.s2),
              Text(
                'Terakhir diperbarui: ${_formatTime(point.fetchedAt!)}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s3),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: onOpenRoute,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, AppSpacing.minTouchTarget),
                ),
                icon: const Icon(
                  Icons.directions_outlined,
                  semanticLabel: 'Buka rute',
                ),
                label: const Text('Rute'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilitiesCard extends StatelessWidget {
  const _FacilitiesCard({required this.point});

  final AssemblyPoint point;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kapasitas & Fasilitas', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              children: [
                _FacilityPill(
                  icon: Icons.groups_outlined,
                  label: 'Kapasitas ${point.capacity} orang',
                  available: true,
                ),
                _FacilityPill(
                  icon: Icons.water_drop_outlined,
                  label: point.hasWater ? 'Air Bersih Tersedia' : 'Tanpa Air Bersih',
                  available: point.hasWater,
                ),
                _FacilityPill(
                  icon: Icons.wc_outlined,
                  label: point.hasSanitation ? 'MCK Tersedia' : 'Tanpa MCK',
                  available: point.hasSanitation,
                ),
                _FacilityPill(
                  icon: Icons.accessible,
                  label: point.isDisabilityAccessible
                      ? 'Akses Disabilitas'
                      : 'Akses Disabilitas Terbatas',
                  available: point.isDisabilityAccessible,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilityPill extends StatelessWidget {
  const _FacilityPill({
    required this.icon,
    required this.label,
    required this.available,
  });

  final IconData icon;
  final String label;
  final bool available;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: available
            ? scheme.secondaryContainer
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: available
                  ? scheme.onSecondaryContainer
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.s2),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: available
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteSectionCard extends StatelessWidget {
  const _RouteSectionCard({
    required this.point,
    required this.origin,
    required this.travelMode,
    required this.onModeChanged,
    required this.routeAsync,
    required this.onRetryRoute,
    required this.onUseMyLocation,
    super.key,
  });

  final AssemblyPoint point;
  final LatLng origin;
  final String travelMode;
  final ValueChanged<String> onModeChanged;
  final AsyncValue<EvacuationRoute> routeAsync;
  final VoidCallback onRetryRoute;
  final VoidCallback onUseMyLocation;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final destination = LatLng(point.lat, point.lng);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Rute Evakuasi', style: textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: onUseMyLocation,
                  icon: const Icon(Icons.my_location, size: 16),
                  label: const Text('Lokasi Saya'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'foot',
                  icon: Icon(Icons.directions_walk),
                  label: Text('Jalan Kaki'),
                ),
                ButtonSegment(
                  value: 'car',
                  icon: Icon(Icons.directions_car),
                  label: Text('Kendaraan'),
                ),
              ],
              selected: {travelMode},
              onSelectionChanged: (set) => onModeChanged(set.first),
            ),
            const SizedBox(height: AppSpacing.s3),
            routeAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.s4),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ApiException.fromError(err).userFriendlyMessage,
                    style: textTheme.bodyMedium?.copyWith(color: scheme.error),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  TextButton(
                    onPressed: onRetryRoute,
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
              data: (route) {
                final polylinePoints = route.geometryPoints.isNotEmpty
                    ? route.geometryPoints
                    : [origin, destination];
                final distanceKm = (route.distanceMeters / 1000).toStringAsFixed(1);
                final durationMinutes = (route.durationSeconds / 60).ceil();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (route.isStraightLineFallback) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.s3),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(color: scheme.error),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: scheme.onErrorContainer,
                                  semanticLabel: 'Peringatan rute',
                                ),
                                const SizedBox(width: AppSpacing.s2),
                                Expanded(
                                  child: Text(
                                    'Jarak garis lurus, rute tidak tersedia',
                                    style: textTheme.titleSmall?.copyWith(
                                      color: scheme.onErrorContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (route.fallbackReason != null &&
                                route.fallbackReason!.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.s1),
                              Text(
                                route.fallbackReason!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onErrorContainer,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.s2),
                            TextButton.icon(
                              onPressed: onRetryRoute,
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Coba Muat Ulang Rute'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s2),
                    ],
                    Wrap(
                      spacing: AppSpacing.s2,
                      runSpacing: AppSpacing.s1,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(Icons.route, size: 18, color: scheme.primary),
                        Text(
                          route.isStraightLineFallback
                              ? 'Perkiraan ~$distanceKm km • ~$durationMinutes menit'
                              : '$distanceKm km • Estimasi $durationMinutes menit',
                          style: textTheme.titleSmall,
                        ),
                        if (route.isSample)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: scheme.secondaryContainer,
                            label: Text(
                              'Data contoh',
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    Text(
                      (!route.isSample && !route.isStraightLineFallback)
                          ? '${route.attribution} • Layanan rute: ${route.displayProviderName}'
                          : route.attribution,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s3),
                    SizedBox(
                      height: 220,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: OsmMapCanvas(
                          initialCenter: destination,
                          initialZoom: 12.0,
                          polylines: [
                            Polyline(
                              points: polylinePoints,
                              strokeWidth: 4.5,
                              pattern: route.isStraightLineFallback
                                  ? StrokePattern.dashed(
                                      segments: const <double>[10, 6],
                                    )
                                  : const StrokePattern.solid(),
                              color: route.isStraightLineFallback
                                  ? scheme.error
                                  : scheme.primary,
                            ),
                          ],
                          markers: [
                            Marker(
                              point: origin,
                              width: 24,
                              height: 24,
                              child: const UserLocationMarker(),
                            ),
                            Marker(
                              point: destination,
                              width: AppSpacing.minTouchTarget,
                              height: AppSpacing.minTouchTarget,
                              child: PointMapMarker(
                                point: point,
                                selected: true,
                                onTap: () {},
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotosCard extends StatelessWidget {
  const _PhotosCard({required this.photos});

  final List<PointPhoto> photos;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Foto Lokasi (${photos.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s2),
            for (final photo in photos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_outlined),
                title: Text('Foto ${photo.id} (${photo.contentType})'),
                subtitle: Text(photo.url),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportPointDialog extends ConsumerStatefulWidget {
  const _ReportPointDialog({required this.point});

  final AssemblyPoint point;

  @override
  ConsumerState<_ReportPointDialog> createState() => _ReportPointDialogState();
}

class _ReportPointDialogState extends ConsumerState<_ReportPointDialog> {
  PointReportType _selectedType = PointReportType.signFaded;
  final _noteController = TextEditingController();
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref.read(pointsRepositoryProvider).createReport(
            widget.point.id,
            type: _selectedType,
            note: _noteController.text.trim().isEmpty
                ? null
                : _noteController.text.trim(),
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (err) {
      final apiErr = ApiException.fromError(err);
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = apiErr.userFriendlyMessage;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Lapor Kondisi Titik'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.point.name,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.s3),
            DropdownButtonFormField<PointReportType>(
              initialValue: _selectedType,
              decoration: const InputDecoration(
                labelText: 'Jenis Kondisi',
                border: OutlineInputBorder(),
              ),
              items: PointReportType.values
                  .map(
                    (type) => DropdownMenuItem(
                      value: type,
                      child: Text(type.label),
                    ),
                  )
                  .toList(growable: false),
              onChanged: _submitting
                  ? null
                  : (val) {
                      if (val != null) setState(() => _selectedType = val);
                    },
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _noteController,
              enabled: !_submitting,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan tambahan (opsional)',
                hintText: 'Contoh: Papan petunjuk arah tertutup pohon tumbang',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: AppSpacing.s3),
              Text(
                _errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kirim Laporan'),
        ),
      ],
    );
  }
}

String _formatTime(DateTime dt) {
  final local = dt.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month}/${local.year} $hh:$mm';
}
