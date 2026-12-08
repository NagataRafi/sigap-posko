import 'package:material_ui/material_ui.dart';

import '../theme/design_tokens.dart';
import '../theme/semantic_colors.dart';
import 'compliance_constants.dart';

/// Banner disclaimer permanen sesuai komponen `Banner/Disclaimer/Full` dan
/// `Banner/Disclaimer/Compact`.
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({
    this.compact = true,
    this.onInfoTap,
    super.key,
  });

  final bool compact;
  final VoidCallback? onInfoTap;

  @override
  Widget build(BuildContext context) {
    final semantic =
        Theme.of(context).extension<SemanticColors>() ?? SemanticColors.light;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: ComplianceConstants.disclaimerFull,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        decoration: BoxDecoration(
          color: semantic.warningContainer,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: semantic.warning),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              Icons.info_outline,
              size: 20,
              color: semantic.warning,
            ),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                compact
                    ? ComplianceConstants.disclaimerShort
                    : ComplianceConstants.disclaimerFull,
                style: (compact ? textTheme.labelMedium : textTheme.bodySmall)
                    ?.copyWith(color: semantic.onWarningContainer),
              ),
            ),
            if (onInfoTap != null)
              IconButton(
                onPressed: onInfoTap,
                tooltip: 'Tentang & Atribusi',
                constraints: const BoxConstraints(
                  minWidth: AppSpacing.minTouchTarget,
                  minHeight: AppSpacing.minTouchTarget,
                ),
                icon: Icon(
                  Icons.chevron_right,
                  color: semantic.onWarningContainer,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
