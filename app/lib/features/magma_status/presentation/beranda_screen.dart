import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_error.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../about/presentation/state_placeholder_screens.dart';
import '../../auth/data/auth_providers.dart';
import '../../points/data/points_providers.dart';
import '../../points/domain/assembly_point.dart';
import '../data/magma_providers.dart';
import '../domain/magma_status_item.dart';

/// Memformat `DateTime` UTC ke tampilan WIB (`UTC+7`) ringkas untuk pengguna Indonesia.
String formatWibDateTime(DateTime utcTime) {
  final wib = utcTime.toUtc().add(const Duration(hours: 7));
  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final hh = wib.hour.toString().padLeft(2, '0');
  final mm = wib.minute.toString().padLeft(2, '0');
  return '${wib.day} ${months[wib.month - 1]} ${wib.year}, $hh:$mm WIB';
}

/// Layar 01 — Beranda (serta Web-01 pada viewport desktop `>= 840dp`).
class BerandaScreen extends ConsumerWidget {
  const BerandaScreen({super.key});

  Future<void> _refreshAll(WidgetRef ref) async {
    ref.invalidate(magmaStatusFeedProvider);
    ref.invalidate(assemblyPointsProvider);
    await Future.wait([
      ref.read(magmaStatusFeedProvider.future).catchError((_) => throw ''),
      ref.read(assemblyPointsProvider.future).catchError((_) => throw ''),
    ]).catchError((_) => <Object>[]);
  }

  void _handleProposePoint(
    BuildContext context,
    AuthSessionState authState,
  ) {
    if (!authState.canSubmitCommunityData) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Silakan masuk terlebih dahulu untuk mengusulkan titik kumpul.',
          ),
        ),
      );
      context.push(AppRoutes.auth);
      return;
    }
    context.push(AppRoutes.pointNew);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(magmaStatusFeedProvider);
    final pointsAsync = ref.watch(assemblyPointsProvider);
    final authState = ref.watch(authSessionProvider);
    final config = ref.watch(appConfigProvider);
    final isWide =
        MediaQuery.sizeOf(context).width >= AppBreakpoints.webDesktop;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang Data',
            onPressed: () => _refreshAll(ref),
            icon: const Icon(Icons.refresh),
          ),
          TextButton.icon(
            onPressed: () => context.push(AppRoutes.auth),
            icon: Icon(
              authState.isAuthenticated
                  ? Icons.verified_user_outlined
                  : Icons.person_outline,
            ),
            label: Text(
              authState.isAuthenticated
                  ? authState.user!.role.label
                  : authState.isGuestReadOnly
                      ? 'Tamu'
                      : 'Masuk',
            ),
          ),
          IconButton(
            tooltip: 'Tentang & Atribusi',
            onPressed: () => context.push(AppRoutes.about),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(ref),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.s4),
          children: [
            DisclaimerBanner(
              compact: false,
              onInfoTap: () => context.push(AppRoutes.about),
            ),
            if (config.useMock) ...[
              const SizedBox(height: AppSpacing.s2),
              Semantics(
                label: 'Mode data contoh aktif',
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s3,
                    vertical: AppSpacing.s2,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        size: 18,
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                        semanticLabel: 'Mode data contoh',
                      ),
                      const SizedBox(width: AppSpacing.s2),
                      Expanded(
                        child: Text(
                          'Mode data contoh (simulasi lokal, bukan koneksi server produksi)',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSecondaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s4),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: _MagmaStatusSection(
                      feedAsync: feedAsync,
                      onRetry: () => _refreshAll(ref),
                      onOpenChecklist: () => context.go(AppRoutes.checklist),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s4),
                  Expanded(
                    flex: 5,
                    child: _NearestPointsSection(
                      pointsAsync: pointsAsync,
                      onOpenMap: () => context.go(AppRoutes.map),
                      onProposePoint: () =>
                          _handleProposePoint(context, authState),
                      onRetry: () => _refreshAll(ref),
                    ),
                  ),
                ],
              )
            else ...[
              _MagmaStatusSection(
                feedAsync: feedAsync,
                onRetry: () => _refreshAll(ref),
                onOpenChecklist: () => context.go(AppRoutes.checklist),
              ),
              const SizedBox(height: AppSpacing.s5),
              _NearestPointsSection(
                pointsAsync: pointsAsync,
                onOpenMap: () => context.go(AppRoutes.map),
                onProposePoint: () => _handleProposePoint(context, authState),
                onRetry: () => _refreshAll(ref),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MagmaStatusSection extends StatelessWidget {
  const _MagmaStatusSection({
    required this.feedAsync,
    required this.onRetry,
    required this.onOpenChecklist,
  });

  final AsyncValue<MagmaStatusFeed> feedAsync;
  final VoidCallback onRetry;
  final VoidCallback onOpenChecklist;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Status Aktivitas Geologi',
                style: textTheme.titleLarge,
              ),
            ),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Perbarui'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s2),
        feedAsync.when(
          loading: () => const LoadingStateView(),
          error: (error, _) {
            final apiErr = ApiException.fromError(error);
            return ErrorStateView(
              message: apiErr.userFriendlyMessage,
              onRetry: onRetry,
              onOpenOfflineChecklist: onOpenChecklist,
            );
          },
          data: (feed) {
            if (feed.items.isEmpty) {
              return EmptyStateView(
                title: 'Belum ada data status geologi',
                subtitle: 'Coba muat ulang beberapa saat lagi.',
                onRetry: onRetry,
              );
            }
            final showOfflineBanner =
                feed.isFromCache || feed.clientFreshness == DataFreshness.stale;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showOfflineBanner) ...[
                  OfflineCacheBanner(
                    freshness: feed.clientFreshness,
                    lastFetchedLabel: formatWibDateTime(feed.fetchedAt),
                    onRetry: onRetry,
                  ),
                  const SizedBox(height: AppSpacing.s3),
                ],
                for (final item in feed.items) ...[
                  _MagmaStatusCard(item: item, onRefreshTap: onRetry),
                  const SizedBox(height: AppSpacing.s3),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _MagmaStatusCard extends StatelessWidget {
  const _MagmaStatusCard({
    required this.item,
    required this.onRefreshTap,
  });

  final MagmaStatusItem item;
  final VoidCallback onRefreshTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        item.region,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s2),
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  onTap: onRefreshTap,
                  child: FreshnessBadge(freshness: item.freshness),
                ),
              ],
            ),
            if (item.isSample) ...[
              const SizedBox(height: AppSpacing.s2),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s2,
                  vertical: AppSpacing.s1,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: Text(
                  item.sampleLabel ?? 'Data contoh',
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.s3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                item.rawText,
                style: textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            const AttributionBadge.magma(),
            const SizedBox(height: AppSpacing.s1),
            Text(
              'Terbit: ${formatWibDateTime(item.issuedAt)} • '
              'Diperbarui: ${formatWibDateTime(item.fetchedAt)}',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              ComplianceConstants.disclaimerShort,
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NearestPointsSection extends StatelessWidget {
  const _NearestPointsSection({
    required this.pointsAsync,
    required this.onOpenMap,
    required this.onProposePoint,
    required this.onRetry,
  });

  final AsyncValue<AssemblyPointListResult> pointsAsync;
  final VoidCallback onOpenMap;
  final VoidCallback onProposePoint;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Titik Kumpul Terdekat', style: textTheme.titleLarge),
        const SizedBox(height: AppSpacing.s2),
        pointsAsync.when(
          loading: () => const LoadingStateView(),
          error: (error, _) {
            final apiErr = ApiException.fromError(error);
            return ErrorStateView(
              message: apiErr.userFriendlyMessage,
              onRetry: onRetry,
            );
          },
          data: (result) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SummaryStatusCard(
                        status: AssemblyPointStatus.verified,
                        count: result.verifiedSummary.count,
                        capacity: result.verifiedSummary.totalCapacity,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    Expanded(
                      child: _SummaryStatusCard(
                        status: AssemblyPointStatus.community,
                        count: result.communitySummary.count,
                        capacity: result.communitySummary.totalCapacity,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s3),
                if (result.items.isEmpty)
                  EmptyStateView(
                    title: 'Belum ada titik kumpul di sekitar Anda',
                    subtitle: 'Buka peta atau usulkan titik kumpul baru.',
                    onRetry: onRetry,
                    secondaryLabel: 'Usulkan Titik',
                    onSecondaryAction: onProposePoint,
                  )
                else
                  for (final point in result.items.take(3)) ...[
                    Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        onTap: () =>
                            context.push(AppRoutes.pointDetailPath(point.id)),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.s4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PointStatusChip(status: point.status),
                              const SizedBox(height: AppSpacing.s2),
                              Text(point.name, style: textTheme.titleMedium),
                              if (point.address != null) ...[
                                const SizedBox(height: AppSpacing.s1),
                                Text(
                                  point.address!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.s2),
                              Wrap(
                                spacing: AppSpacing.s3,
                                runSpacing: AppSpacing.s1,
                                children: [
                                  if (point.distanceKm != null)
                                    Text(
                                      '${point.distanceKm!.toStringAsFixed(1)} km',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: scheme.primary,
                                      ),
                                    ),
                                  Text(
                                    'Kapasitas ${point.capacity} orang',
                                    style: textTheme.bodySmall,
                                  ),
                                  if (point.hasWater)
                                    const Text(
                                      'Air bersih',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  if (point.isDisabilityAccessible)
                                    const Text(
                                      'Ramah disabilitas',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s2),
                  ],
                const SizedBox(height: AppSpacing.s2),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onOpenMap,
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Buka Peta'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s2),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onProposePoint,
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: const Text('Usulkan Titik'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SummaryStatusCard extends StatelessWidget {
  const _SummaryStatusCard({
    required this.status,
    required this.count,
    required this.capacity,
  });

  final AssemblyPointStatus status;
  final int count;
  final int capacity;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PointStatusChip(status: status),
            const SizedBox(height: AppSpacing.s2),
            Text('$count titik', style: textTheme.titleMedium),
            Text(
              'Kapasitas: $capacity orang',
              style: textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
