import 'package:material_ui/material_ui.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';

/// Layar 07 — Validator Relawan (serta Web-03 pada viewport desktop). Kerangka saja.
class ValidatorScreen extends StatelessWidget {
  const ValidatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Validator Relawan')),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kerangka Layar 07 / Web-03 — Antrean & Audit Validator'),
            SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: [
                PointStatusChip(status: AssemblyPointStatus.community),
                PointStatusChip(status: AssemblyPointStatus.verified),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
