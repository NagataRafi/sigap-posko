import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/semantic_colors.dart';

/// Komponen reusable State: Loading (`10-State-Loading`).
class LoadingStateView extends StatelessWidget {
  const LoadingStateView({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 2; i++) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 18,
                    width: 180,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Container(
                    height: 56,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s3),
        ],
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.s2),
            child: CircularProgressIndicator(),
          ),
        ),
      ],
    );
  }
}

/// Komponen reusable State: Kosong (`11-State-Kosong`).
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    this.title = 'Belum ada data tersedia',
    this.subtitle = 'Coba muat ulang atau ubah filter pencarian Anda.',
    this.onRetry,
    this.onSecondaryAction,
    this.secondaryLabel,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onRetry;
  final VoidCallback? onSecondaryAction;
  final String? secondaryLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 40,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.s3),
            Text(
              title,
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              subtitle,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null || onSecondaryAction != null) ...[
              const SizedBox(height: AppSpacing.s4),
              Wrap(
                spacing: AppSpacing.s2,
                runSpacing: AppSpacing.s2,
                alignment: WrapAlignment.center,
                children: [
                  if (onRetry != null)
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Muat Ulang'),
                    ),
                  if (onSecondaryAction != null && secondaryLabel != null)
                    FilledButton(
                      onPressed: onSecondaryAction,
                      child: Text(secondaryLabel!),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Komponen reusable State: Error (`12-State-Error`).
class ErrorStateView extends StatelessWidget {
  const ErrorStateView({
    required this.message,
    this.onRetry,
    this.onOpenOfflineChecklist,
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onOpenOfflineChecklist;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: scheme.onErrorContainer),
                const SizedBox(width: AppSpacing.s2),
                Expanded(
                  child: Text(
                    'Gagal Memuat Data',
                    style: textTheme.titleMedium?.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s2),
            Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              children: [
                if (onRetry != null)
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Muat Ulang'),
                  ),
                if (onOpenOfflineChecklist != null)
                  OutlinedButton.icon(
                    onPressed: onOpenOfflineChecklist,
                    icon: const Icon(Icons.checklist),
                    label: const Text('Buka Checklist Offline'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Strip penanda mode offline / cache kedaluwarsa (`13-State-Offline-Cache-Kedaluwarsa`).
class OfflineCacheBanner extends StatelessWidget {
  const OfflineCacheBanner({
    required this.freshness,
    required this.lastFetchedLabel,
    this.onRetry,
    super.key,
  });

  final DataFreshness freshness;
  final String lastFetchedLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic =
        Theme.of(context).extension<SemanticColors>() ?? SemanticColors.light;
    final isStale = freshness == DataFreshness.stale;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s3),
      decoration: BoxDecoration(
        color: isStale ? scheme.errorContainer : semantic.infoContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: isStale ? scheme.error : semantic.info,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isStale ? Icons.cloud_off_outlined : Icons.offline_pin_outlined,
            color: isStale ? scheme.onErrorContainer : semantic.onInfoContainer,
          ),
          const SizedBox(width: AppSpacing.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isStale
                      ? 'Data Cache Kedaluwarsa (> 24 jam)'
                      : 'Menampilkan Data Cache Luring',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: isStale
                            ? scheme.onErrorContainer
                            : semantic.onInfoContainer,
                      ),
                ),
                Text(
                  'Pembaruan terakhir: $lastFetchedLabel. Data ini bukan data terkini.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isStale
                            ? scheme.onErrorContainer
                            : semantic.onInfoContainer,
                      ),
                ),
              ],
            ),
          ),
          if (onRetry != null)
            IconButton(
              tooltip: 'Periksa Koneksi & Muat Ulang',
              onPressed: onRetry,
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              icon: Icon(
                Icons.refresh,
                color: isStale
                    ? scheme.onErrorContainer
                    : semantic.onInfoContainer,
              ),
            ),
        ],
      ),
    );
  }
}

/// Layar 10 — State: Loading.
class LoadingStateScreen extends StatelessWidget {
  const LoadingStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Memuat Data')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        children: const [
          DisclaimerBanner(compact: true),
          SizedBox(height: AppSpacing.s4),
          LoadingStateView(),
        ],
      ),
    );
  }
}

/// Layar 11 — State: Kosong.
class EmptyStateScreen extends StatelessWidget {
  const EmptyStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Data Kosong')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: EmptyStateView(
          title: 'Tidak ada titik kumpul yang cocok',
          subtitle: 'Coba atur ulang filter atau usulkan titik kumpul baru.',
          onRetry: () => context.go(AppRoutes.map),
          secondaryLabel: 'Usulkan Titik Baru',
          onSecondaryAction: () => context.push(AppRoutes.pointNew),
        ),
      ),
    );
  }
}

/// Layar 12 — State: Error.
class ErrorStateScreen extends StatelessWidget {
  const ErrorStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gagal Memuat')),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: ErrorStateView(
          message:
              'Tidak dapat terhubung ke server SIGAP-Posko. Periksa koneksi Anda.',
          onRetry: () => context.go(AppRoutes.beranda),
          onOpenOfflineChecklist: () => context.go(AppRoutes.checklist),
        ),
      ),
    );
  }
}

/// Layar 13 — State: Offline / Cache Kedaluwarsa.
class OfflineExpiredStateScreen extends StatelessWidget {
  const OfflineExpiredStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Mode Offline / Cache Kedaluwarsa')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        children: [
          const DisclaimerBanner(compact: false),
          const SizedBox(height: AppSpacing.s3),
          OfflineCacheBanner(
            freshness: DataFreshness.stale,
            lastFetchedLabel: '> 24 jam yang lalu',
            onRetry: () => context.go(AppRoutes.beranda),
          ),
          const SizedBox(height: AppSpacing.s4),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Data Tersimpan (Kedaluwarsa)',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      const FreshnessBadge(freshness: DataFreshness.stale),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  Text(
                    ComplianceConstants.disclaimerShort,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  const AttributionBadge.magma(),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          FilledButton.icon(
            onPressed: () => context.go(AppRoutes.beranda),
            icon: const Icon(Icons.refresh),
            label: const Text('Periksa Koneksi & Muat Ulang'),
          ),
        ],
      ),
    );
  }
}
