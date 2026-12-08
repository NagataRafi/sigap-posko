import 'package:material_ui/material_ui.dart';

import '../theme/design_tokens.dart';
import '../theme/semantic_colors.dart';

/// Status kesegaran data MAGMA sesuai kontrak OpenAPI (`fresh` | `cache` | `stale`).
enum DataFreshness {
  fresh,
  cache,
  stale;

  String get label => switch (this) {
        DataFreshness.fresh => 'Terbaru',
        DataFreshness.cache => 'Cache',
        DataFreshness.stale => 'Kedaluwarsa',
      };

  static DataFreshness fromApiValue(String? value) {
    return switch (value?.toLowerCase()) {
      'fresh' => DataFreshness.fresh,
      'cache' => DataFreshness.cache,
      'stale' => DataFreshness.stale,
      _ => DataFreshness.cache,
    };
  }
}

/// Penanda kesegaran data (`Terbaru` / `Cache` / `Kedaluwarsa`) dengan ikon + warna + label.
class FreshnessBadge extends StatelessWidget {
  const FreshnessBadge({
    required this.freshness,
    super.key,
  });

  final DataFreshness freshness;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic =
        Theme.of(context).extension<SemanticColors>() ?? SemanticColors.light;

    final (Color bg, Color fg, Color border, IconData icon) =
        switch (freshness) {
      DataFreshness.fresh => (
          semantic.successContainer,
          semantic.onSuccessContainer,
          semantic.success,
          Icons.check_circle_outline,
        ),
      DataFreshness.cache => (
          semantic.infoContainer,
          semantic.onInfoContainer,
          semantic.info,
          Icons.cloud_done_outlined,
        ),
      DataFreshness.stale => (
          scheme.errorContainer,
          scheme.onErrorContainer,
          scheme.error,
          Icons.warning_amber_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s2,
        vertical: AppSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: AppSpacing.s1),
          Text(
            freshness.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
