import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';

/// Layar 08 — Posko (kerangka).
class PoskoScreen extends StatelessWidget {
  const PoskoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Posko'),
        actions: [
          IconButton(
            tooltip: 'Validator Relawan',
            onPressed: () => context.push(AppRoutes.validator),
            icon: const Icon(Icons.verified_user_outlined),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kerangka Layar 08 — Manajemen Logistik & Piket Posko'),
            const SizedBox(height: AppSpacing.s3),
            OutlinedButton(
              onPressed: () => context.push(AppRoutes.validator),
              child: const Text('Buka Layar Validator (07)'),
            ),
          ],
        ),
      ),
    );
  }
}
