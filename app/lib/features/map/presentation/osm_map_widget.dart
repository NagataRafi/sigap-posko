import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../points/domain/assembly_point.dart';

/// Dapat di-override ke `false` di widget test agar tidak memicu unduhan tile
/// jaringan saat pengujian offline.
final enableOsmNetworkTilesProvider = Provider<bool>((ref) => true);

/// Default pusat peta area Merapi/Sleman saat lokasi pengguna belum tersedia.
const kDefaultMapCenter = LatLng(-7.6800, 110.4150);

/// Kanvas peta OSM menggunakan `flutter_map` dan `AttributionBadge.osm()`.
/// Tidak memakai widget atribusi bawaan `flutter_map`.
class OsmMapCanvas extends ConsumerWidget {
  const OsmMapCanvas({
    required this.initialCenter,
    this.initialZoom = 12.5,
    this.mapController,
    this.markers = const [],
    this.polylines = const [],
    this.onTap,
    this.onPositionChanged,
    super.key,
  });

  final LatLng initialCenter;
  final double initialZoom;
  final MapController? mapController;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final void Function(TapPosition tapPosition, LatLng point)? onTap;
  final void Function(MapCamera camera, bool hasGesture)? onPositionChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enableTiles = ref.watch(enableOsmNetworkTilesProvider);
    final scheme = Theme.of(context).colorScheme;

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
                keepBuffer: 2,
                maxNativeZoom: 19,
              )
            else
              ColoredBox(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                child: const SizedBox.expand(),
              ),
            if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
            if (markers.isNotEmpty) MarkerLayer(markers: markers),
          ],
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
