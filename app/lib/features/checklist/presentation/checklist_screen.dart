import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/design_tokens.dart';
import '../../about/presentation/state_placeholder_screens.dart';
import '../../magma_status/data/magma_providers.dart';
import '../../magma_status/domain/magma_status_item.dart';
import '../data/checklist_providers.dart';
import '../domain/checklist_models.dart';

/// Layar Checklist Kesiapsiagaan (`05-Checklist-Kesiapsiagaan`).
class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key});

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  static const _hazards = <(String code, String label, IconData icon)>[
    ('erupsi', 'Erupsi', Icons.volcano_outlined),
    ('gempa', 'Gempa & Tsunami', Icons.waves_outlined),
    ('longsor', 'Longsor', Icons.terrain_outlined),
  ];

  static const _vulnerableGroups = <(String tag, String label)>[
    ('lansia', 'Lansia'),
    ('balita', 'Balita'),
    ('disabilitas', 'Disabilitas'),
  ];

  final Set<String> _selectedVulnerableTags = <String>{};

  @override
  Widget build(BuildContext context) {
    final magmaAsync = ref.watch(magmaStatusFeedProvider);
    final progressAsync = ref.watch(checklistProgressProvider);
    final checkedIds = progressAsync.value ?? const <String>{};

    return DefaultTabController(
      length: _hazards.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Checklist Kesiapsiagaan'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: _hazards
                .map(
                  (h) => Tab(
                    icon: Icon(h.$3, semanticLabel: h.$2),
                    text: h.$2,
                  ),
                )
                .toList(growable: false),
          ),
        ),
        body: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.s3,
                AppSpacing.s2,
                AppSpacing.s3,
                AppSpacing.s1,
              ),
              child: DisclaimerBanner(compact: true),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s3,
                vertical: AppSpacing.s1,
              ),
              child: _MagmaReferenceStrip(magmaAsync: magmaAsync),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s3,
                vertical: AppSpacing.s1,
              ),
              child: Row(
                children: [
                  Text(
                    'Kelompok rentan:',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(width: AppSpacing.s2),
                  for (final group in _vulnerableGroups) ...[
                    FilterChip(
                      label: Text(group.$2),
                      selected: _selectedVulnerableTags.contains(group.$1),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedVulnerableTags.add(group.$1);
                          } else {
                            _selectedVulnerableTags.remove(group.$1);
                          }
                        });
                      },
                    ),
                    const SizedBox(width: AppSpacing.s2),
                  ],
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: _hazards
                    .map(
                      (h) => _HazardChecklistTab(
                        hazardCode: h.$1,
                        selectedVulnerableTags: _selectedVulnerableTags,
                        checkedIds: checkedIds,
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Menampilkan rujukan tingkat aktivitas MAGMA apa adanya (`rawText`), tanpa tafsir sendiri.
class _MagmaReferenceStrip extends StatelessWidget {
  const _MagmaReferenceStrip({required this.magmaAsync});

  final AsyncValue<MagmaStatusFeed> magmaAsync;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return magmaAsync.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => const SizedBox.shrink(),
      data: (feed) {
        if (feed.items.isEmpty) return const SizedBox.shrink();
        final primary = feed.items.first;
        return Card(
          margin: EdgeInsets.zero,
          color: scheme.surfaceContainerLow,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.s2,
                  runSpacing: AppSpacing.s1,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const AttributionBadge.magma(),
                    FreshnessBadge(freshness: primary.freshness),
                    if (primary.isSample)
                      const Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('Data contoh'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s1),
                Text(
                  '${primary.name}: ${primary.rawText}',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HazardChecklistTab extends ConsumerWidget {
  const _HazardChecklistTab({
    required this.hazardCode,
    required this.selectedVulnerableTags,
    required this.checkedIds,
  });

  final String hazardCode;
  final Set<String> selectedVulnerableTags;
  final Set<String> checkedIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groupsAsync = ref.watch(checklistGroupsProvider(hazardCode));

    return groupsAsync.when(
      loading: () => const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: LoadingStateView(),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: ErrorStateView(
          message: ApiException.fromError(err).userFriendlyMessage,
          onRetry: () => ref.invalidate(checklistGroupsProvider(hazardCode)),
        ),
      ),
      data: (groups) {
        final filteredGroups = groups
            .map((g) {
              if (selectedVulnerableTags.isEmpty) return g;
              final matching = g.items
                  .where(
                    (item) => item.vulnerableTags.any(
                      (tag) => selectedVulnerableTags.contains(tag),
                    ),
                  )
                  .toList(growable: false);
              return ChecklistGroup(
                hazard: g.hazard,
                level: g.level,
                title: g.title,
                source: g.source,
                items: matching,
              );
            })
            .where((g) => g.items.isNotEmpty)
            .toList(growable: false);

        if (filteredGroups.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: EmptyStateView(
                title: 'Tidak ada item checklist cocok',
                subtitle:
                    'Coba nonaktifkan sebagian filter kelompok rentan untuk melihat seluruh item.',
                onRetry: () =>
                    ref.invalidate(checklistGroupsProvider(hazardCode)),
              ),
            ),
          );
        }

        final allItems = filteredGroups.expand((g) => g.items).toList();
        final completedCount =
            allItems.where((i) => checkedIds.contains(i.id)).length;
        final ratio = allItems.isEmpty ? 0.0 : completedCount / allItems.length;

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.s4),
          children: [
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
                            'Progres Kesiapsiagaan Lokal: $completedCount / ${allItems.length}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (completedCount > 0)
                          TextButton(
                            onPressed: () => ref
                                .read(checklistProgressProvider.notifier)
                                .resetForIds(allItems.map((e) => e.id)),
                            child: const Text('Reset'),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    LinearProgressIndicator(value: ratio),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            for (final group in filteredGroups) ...[
              Text(
                group.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s1),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    semanticLabel: 'Sumber checklist',
                  ),
                  const SizedBox(width: AppSpacing.s1),
                  Expanded(
                    child: Text(
                      'Sumber: ${group.displaySource}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s2),
              for (final item in group.items)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s2),
                  child: CheckboxListTile(
                    value: checkedIds.contains(item.id),
                    onChanged: (_) => ref
                        .read(checklistProgressProvider.notifier)
                        .toggle(item.id),
                    title: Text(item.label),
                    subtitle: Wrap(
                      spacing: AppSpacing.s1,
                      runSpacing: AppSpacing.s1,
                      children: [
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            item.priority == 'wajib' ? 'Wajib' : 'Dianjurkan',
                          ),
                        ),
                        for (final tag in item.vulnerableTags)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(_vulnerableLabel(tag)),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.s2),
            ],
          ],
        );
      },
    );
  }
}

String _vulnerableLabel(String tag) {
  return switch (tag) {
    'lansia' => 'Lansia',
    'balita' => 'Balita',
    'disabilitas' => 'Disabilitas',
    _ => tag,
  };
}
