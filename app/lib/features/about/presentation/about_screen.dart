import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/theme/design_tokens.dart';

/// Layar 09 — Tentang & Atribusi (kerangka kepatuhan wajib).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang & Atribusi')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        children: [
          const DisclaimerBanner(compact: false),
          const SizedBox(height: AppSpacing.s4),
          Text('Identitas Independen', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          const Text(ComplianceConstants.independentIdentityNote),
          const SizedBox(height: AppSpacing.s4),
          Text('Atribusi Sumber Data & Peta', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s2),
          const AttributionBadge.magma(),
          const SizedBox(height: AppSpacing.s2),
          const AttributionBadge.osm(),
          const SizedBox(height: AppSpacing.s4),
          Text('Status Verifikasi Relawan', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          const Text(ComplianceConstants.volunteerStatusNote),
          const SizedBox(height: AppSpacing.s4),
          Text('Tipografi Terbuka', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s1),
          const Text('Font Inter — SIL Open Font License 1.1 (aset lokal).'),
        ],
      ),
    );
  }
}
