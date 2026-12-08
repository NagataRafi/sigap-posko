import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';

/// Layar 03 — Detail Titik + Rute (kerangka).
class PointDetailScreen extends StatelessWidget {
  const PointDetailScreen({required this.pointId, super.key});

  final String pointId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Titik & Rute')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kerangka Layar 03 — Detail Titik ($pointId)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s3),
            const PointStatusChip(status: AssemblyPointStatus.verified),
            const SizedBox(height: AppSpacing.s3),
            const AttributionBadge.osm(),
          ],
        ),
      ),
    );
  }
}
