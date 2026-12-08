import 'package:material_ui/material_ui.dart';

import '../theme/design_tokens.dart';
import 'compliance_constants.dart';

/// Widget atribusi bersama untuk sumber data MAGMA Indonesia, PVMBG
/// dan/atau OpenStreetMap.
class AttributionBadge extends StatelessWidget {
  const AttributionBadge({
    this.text = 'Sumber: ${ComplianceConstants.magmaAttribution}',
    this.icon = Icons.public_outlined,
    super.key,
  });

  const AttributionBadge.magma({super.key})
      : text = 'Sumber: ${ComplianceConstants.magmaAttribution}',
        icon = Icons.public_outlined;

  const AttributionBadge.osm({super.key})
      : text = ComplianceConstants.osmAttribution,
        icon = Icons.map_outlined;

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.s1),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
          ),
        ),
      ],
    );
  }
}
