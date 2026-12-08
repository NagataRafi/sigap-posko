import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../data/magma_providers.dart';

/// Layar 01 — Beranda (serta Web-01 pada viewport desktop).
///
/// Versi kerangka: menampilkan banner disclaimer permanen, data contoh MAGMA
/// dari `MagmaRepository` beserta atribusi & kesegaran data, token status titik,
/// dan tautan navigasi ke layar kerangka lainnya.
class BerandaScreen extends ConsumerWidget {
  const BerandaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(magmaStatusFeedProvider);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda'),
        actions: [
          IconButton(
            tooltip: 'Masuk / Daftar',
            onPressed: () => context.push(AppRoutes.auth),
            icon: const Icon(Icons.person_outline),
          ),
          IconButton(
            tooltip: 'Tentang & Atribusi',
            onPressed: () => context.push(AppRoutes.about),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.s4),
        children: [
          DisclaimerBanner(
            compact: false,
            onInfoTap: () => context.push(AppRoutes.about),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text('Status Aktivitas Geologi', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.s2),
          feedAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.s6),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: Text('Gagal memuat data contoh: $error'),
              ),
            ),
            data: (feed) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in feed.items) ...[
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
                                  item.name,
                                  style: textTheme.titleMedium,
                                ),
                              ),
                              FreshnessBadge(freshness: item.freshness),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s1),
                          Text(
                            item.region,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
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
                            '${ComplianceConstants.disclaimerShort} • '
                            '${item.sampleLabel ?? feed.mode}',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s2),
          Text('Status Titik Kumpul', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s2),
          const Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: [
              PointStatusChip(status: AssemblyPointStatus.verified),
              PointStatusChip(
                status: AssemblyPointStatus.community,
                showFullLabel: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s4),
          Text('Navigasi Kerangka Layar (01–13)', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.s2),
          Wrap(
            spacing: AppSpacing.s2,
            runSpacing: AppSpacing.s2,
            children: [
              OutlinedButton(
                onPressed: () =>
                    context.push(AppRoutes.pointDetailPath('pt-001')),
                child: const Text('03 Detail Titik'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.pointNew),
                child: const Text('04 Tambah Titik'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.auth),
                child: const Text('06 Login / Daftar'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.validator),
                child: const Text('07 Validator'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.about),
                child: const Text('09 Tentang'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.stateLoading),
                child: const Text('10 Loading'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.stateEmpty),
                child: const Text('11 Kosong'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.stateError),
                child: const Text('12 Error'),
              ),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.stateOffline),
                child: const Text('13 Offline'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
