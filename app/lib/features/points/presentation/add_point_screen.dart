import 'package:material_ui/material_ui.dart';

import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';

/// Layar 04 — Tambah Titik Kumpul (kerangka).
class AddPointScreen extends StatelessWidget {
  const AddPointScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Titik Kumpul')),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kerangka Layar 04 — Form Usulan Titik Kumpul'),
            SizedBox(height: AppSpacing.s3),
            PointStatusChip(
              status: AssemblyPointStatus.community,
              showFullLabel: true,
            ),
          ],
        ),
      ),
    );
  }
}
