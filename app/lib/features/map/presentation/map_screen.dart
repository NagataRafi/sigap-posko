import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';

/// Layar 02 — Peta Evakuasi (serta Web-02 pada viewport desktop). Kerangka saja.
class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Peta Evakuasi'),
        actions: [
          IconButton(
            tooltip: 'Tambah Titik Kumpul',
            onPressed: () => context.push(AppRoutes.pointNew),
            icon: const Icon(Icons.add_location_alt_outlined),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DisclaimerBanner(compact: true),
            const SizedBox(height: AppSpacing.s4),
            Expanded(
              child: Card(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Kerangka Layar 02 — Peta Evakuasi (flutter_map / OSM)'),
                      const SizedBox(height: AppSpacing.s2),
                      const AttributionBadge.osm(),
                      const SizedBox(height: AppSpacing.s4),
                      OutlinedButton(
                        onPressed: () =>
                            context.push(AppRoutes.pointDetailPath('pt-001')),
                        child: const Text('Buka Contoh Detail Titik (03)'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
