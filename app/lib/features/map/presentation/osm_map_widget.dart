import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../points/domain/assembly_point.dart';
import '../domain/wms_hazard_layer.dart';

/// Dapat di-override ke `false` di widget test agar tidak memicu unduhan tile
/// OSM jaringan saat pengujian.
final enableOsmNetworkTilesProvider = Provider<bool>((ref) => true);

/// Cache provider bersama milik `flutter_map` dengan masa berlaku (1 jam).
/// Pada platform web otomatis menjadi no-op aman sesuai implementasi `flutter_map`.
final mapCachingProvider = Provider<MapCachingProvider>((ref) {
  return BuiltInMapCachingProvider.getOrCreateInstance(
    overrideFreshAge: const Duration(hours: 1),
    maxCacheSize: 150 * 1024 * 1024,
  );
});

/// `TileProvider` untuk ubin OSM; dapat di-override dengan stub di widget test.
final osmTileProviderProvider = Provider<TileProvider>((ref) {
  return NetworkTileProvider(
    cachingProvider: ref.watch(mapCachingProvider),
  );
});

/// `TileProvider` untuk lapisan WMS MAGMA; dapat di-override dengan stub di widget test.
final wmsTileProviderProvider = Provider<TileProvider>((ref) {
  return NetworkTileProvider(
    cachingProvider: ref.watch(mapCachingProvider),
  );
});

/// Default pusat peta area Merapi/Sleman saat lokasi pengguna belum tersedia.
const kDefaultMapCenter = LatLng(-7.6800, 110.4150);

/// Kanvas peta OSM menggunakan `flutter_map` + lapisan WMS opsional (MAGMA, PVMBG)
/// dan `AttributionBadge.osm()`. Tidak memakai widget atribusi bawaan `flutter_map`.
class OsmMapCanvas extends ConsumerWidget {
  const OsmMapCanvas({
    required this.initialCenter,
    this.initialZoom = 12.5,
    this.mapController,
    this.markers = const [],
    this.polylines = const [],
    this.activeWmsLayer,
    this.wmsOpacity = 0.65,
    this.onWmsTileError,
    this.onTap,
    this.onPositionChanged,
    super.key,
  });

  final LatLng initialCenter;
  final double initialZoom;
  final MapController? mapController;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final WmsHazardLayer? activeWmsLayer;
  final double wmsOpacity;
  final VoidCallback? onWmsTileError;
  final void Function(TapPosition tapPosition, LatLng point)? onTap;
  final void Function(MapCamera camera, bool hasGesture)? onPositionChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enableTiles = ref.watch(enableOsmNetworkTilesProvider);
    final config = ref.watch(appConfigProvider);
    final osmTileProvider = ref.watch(osmTileProviderProvider);
    final wmsTileProvider = ref.watch(wmsTileProviderProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: initialCenter,
            initialZoom: initialZoom,
            minZoom: 4,
            maxZoom: 18,
            onTap: onTap,
            onPositionChanged: onPositionChanged,
          ),
          children: [
            if (enableTiles)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'org.sigapposko.sigap_posko',
                tileProvider: osmTileProvider,
                keepBuffer: 2,
                maxNativeZoom: 19,
              )
            else
              ColoredBox(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                child: const SizedBox.expand(),
              ),
            if (activeWmsLayer != null)
              Opacity(
                opacity: wmsOpacity,
                child: TileLayer(
                  key: ValueKey('wms-${activeWmsLayer!.layerName}'),
                  wmsOptions: WMSTileLayerOptions(
                    baseUrl: config.wmsQueryBaseUrl,
                    layers: <String>[activeWmsLayer!.layerName],
                    format: 'image/png',
                    version: '1.1.1',
                    transparent: true,
                    crs: const Epsg3857(),
                  ),
                  tileProvider: wmsTileProvider,
                  userAgentPackageName: 'org.sigapposko.sigap_posko',
                  minZoom: 5,
                  maxZoom: 15,
                  minNativeZoom: 5,
                  maxNativeZoom: 14,
                  keepBuffer: 0,
                  panBuffer: 0,
                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  errorTileCallback: (_, _, _) {
                    if (onWmsTileError != null) {
                      Future.microtask(onWmsTileError!);
                    }
                  },
                ),
              ),
            if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
            if (markers.isNotEmpty) MarkerLayer(markers: markers),
          ],
        ),
        if (activeWmsLayer != null)
          Positioned(
            left: AppSpacing.s2,
            bottom: AppSpacing.s2,
            child: IgnorePointer(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s2,
                      vertical: AppSpacing.s1,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeWmsLayer!.layerName,
                          style: textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const AttributionBadge.magma(),
                        Text(
                          ComplianceConstants.disclaimerShort,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          right: AppSpacing.s2,
          bottom: AppSpacing.s2,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.s2,
                  vertical: AppSpacing.s1,
                ),
                child: AttributionBadge.osm(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Marker titik kumpul dengan pembeda non-warna:
/// - `verified`: ikon perisai centang + border solid hijau
/// - `community`: ikon jam + border putus-putus ungu
class PointMapMarker extends StatelessWidget {
  const PointMapMarker({
    required this.point,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final AssemblyPoint point;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<PointStatusTokens>() ??
        PointStatusTokens.light;
    final style = tokens.forStatus(point.status);
    final size = selected ? 44.0 : 38.0;

    return Semantics(
      button: true,
      selected: selected,
      label: '${point.name}, ${style.label}',
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: SizedBox(
            width: AppSpacing.minTouchTarget,
            height: AppSpacing.minTouchTarget,
            child: Center(
              child: CustomPaint(
                painter: _StatusCircleBorderPainter(
                  color: style.color,
                  dashed: style.borderPattern == PointBorderPattern.dashed,
                  strokeWidth: selected ? 3.0 : 2.2,
                ),
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? style.color : style.background,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: selected ? 8 : 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    style.icon,
                    size: selected ? 22 : 19,
                    color: selected ? Colors.white : style.color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusCircleBorderPainter extends CustomPainter {
  const _StatusCircleBorderPainter({
    required this.color,
    required this.dashed,
    required this.strokeWidth,
  });

  final Color color;
  final bool dashed;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final rect = Offset.zero & size;
    final inset = rect.deflate(strokeWidth / 2);

    if (!dashed) {
      canvas.drawOval(inset, paint);
      return;
    }

    const dashCount = 10;
    const sweepPerDash = (2 * math.pi) / dashCount;
    const drawSweep = sweepPerDash * 0.58;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        inset,
        i * sweepPerDash,
        drawSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StatusCircleBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dashed != dashed ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Marker posisi pengguna saat GPS aktif.
class UserLocationMarker extends StatelessWidget {
  const UserLocationMarker({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Center(
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: primary.withValues(alpha: 0.25),
        ),
        child: Center(
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primary,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ),
    );
  }
}
