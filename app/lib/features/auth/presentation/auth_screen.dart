import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/theme/design_tokens.dart';

/// Layar 06 — Login / Daftar (kerangka).
class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Masuk / Daftar')),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kerangka Layar 06 — Login / Daftar'),
            SizedBox(height: AppSpacing.s2),
            Text(ComplianceConstants.independentIdentityNote),
          ],
        ),
      ),
    );
  }
}
