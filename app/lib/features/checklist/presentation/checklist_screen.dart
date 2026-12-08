import 'package:material_ui/material_ui.dart';

import '../../../core/theme/design_tokens.dart';

/// Layar 05 — Checklist Kesiapsiagaan (kerangka).
class ChecklistScreen extends StatelessWidget {
  const ChecklistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checklist Kesiapsiagaan')),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Text('Kerangka Layar 05 — Checklist Kesiapsiagaan'),
      ),
    );
  }
}
