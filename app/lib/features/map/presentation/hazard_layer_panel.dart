import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/design_tokens.dart';
import '../data/hazard_layer_provider.dart';
import '../domain/wms_hazard_layer.dart';

/// Dapat di-override di widget test agar legenda `GetLegendGraphic` tidak memanggil jaringan asli.
typedef WmsLegendBuilder = Widget Function(
  BuildContext context,
  WmsHazardLayer layer,
  String legendUrl,
);

final wmsLegendWidgetBuilderProvider = Provider<WmsLegendBuilder>((ref) {
  return (context, layer, legendUrl) {
    return Image.network(
      legendUrl,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s2),
        child: Text(
          'Legenda (${layer.layerName}) belum dapat dimuat.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  };
});

/// Membuka bottom sheet pilihan Lapisan Bahaya WMS pada viewport sempit.
Future<void> showHazardLayerBottomSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const FractionallySizedBox(
      heightFactor: 0.85,
      child: HazardLayerPanel(),
    ),
  );
}

/// Panel pilihan Lapisan Bahaya WMS MAGMA (`wms 1.1.1`, 1 aktif sekaligus via radio,
/// default MATI, slider transparansi, legenda GetLegendGraphic, atribusi & disclaimer).
class HazardLayerPanel extends ConsumerWidget {
  const HazardLayerPanel({
    this.onClose,
    super.key,
  });

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layers = ref.watch(magmaWmsLayersProvider);
    final state = ref.watch(hazardLayerControllerProvider);
    final controller = ref.read(hazardLayerControllerProvider.notifier);
    final config = ref.watch(appConfigProvider);
    final legendBuilder = ref.watch(wmsLegendWidgetBuilderProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    WmsHazardLayer? activeLayer;
    if (state.selectedLayerName != null) {
      for (final item in layers) {
        if (item.layerName == state.selectedLayerName) {
          activeLayer = item;
          break;
        }
      }
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s4,
          AppSpacing.s2,
          AppSpacing.s4,
          AppSpacing.s4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Lapisan Bahaya (WMS)',
                    style: textTheme.titleMedium,
                  ),
                ),
                if (onClose != null)
                  IconButton(
                    tooltip: 'Tutup panel lapisan bahaya',
                    onPressed: onClose,
                    icon: const Icon(
                      Icons.close,
                      semanticLabel: 'Tutup panel lapisan bahaya',
                    ),
                  ),
              ],
            ),
            const Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s1,
              children: [
                AttributionBadge.magma(),
              ],
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              '${ComplianceConstants.disclaimerShort}. Rujukan visual lapisan WMS; '
              'bukan penilaian aman atau tidak aman.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.s2),
              Container(
                padding: const EdgeInsets.all(AppSpacing.s2),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  state.errorMessage!,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s2),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Transparansi Lapisan (${(state.opacity * 100).round()}%)',
                    style: textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            Slider(
              value: state.opacity,
              min: 0.15,
              max: 1.0,
              divisions: 17,
              label: '${(state.opacity * 100).round()}%',
              onChanged: state.selectedLayerName == null
                  ? null
                  : (v) => controller.setOpacity(v),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                children: [
                  RadioGroup<String>(
                    groupValue: state.selectedLayerName ?? '',
                    onChanged: (value) {
                      controller.selectLayer(
                        (value == null || value.isEmpty) ? null : value,
                      );
                    },
                    child: Column(
                      children: [
                        const RadioListTile<String>(
                          value: '',
                          title: Text('Mati (Nonaktif)'),
                          subtitle: Text('Hanya tampilkan peta dasar OpenStreetMap'),
                          contentPadding: EdgeInsets.zero,
                        ),
                        for (final layer in layers)
                          RadioListTile<String>(
                            value: layer.layerName,
                            title: Text(layer.title),
                            subtitle: Text(layer.layerName),
                            contentPadding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                  ),
                  if (activeLayer != null && !state.hiddenDueToError) ...[
                    const Divider(),
                    Text(
                      'Legenda: ${activeLayer.layerName}',
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.s2),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      constraints: const BoxConstraints(maxHeight: 160),
                      child: legendBuilder(
                        context,
                        activeLayer,
                        activeLayer.buildLegendUrl(config.wmsQueryBaseUrl),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
