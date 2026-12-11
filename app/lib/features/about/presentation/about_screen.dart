import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/attribution_badge.dart';
import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/theme/design_tokens.dart';

class _ComponentLicense {
  const _ComponentLicense({
    required this.name,
    required this.version,
    required this.license,
    required this.source,
  });

  final String name;
  final String version;
  final String license;
  final String source;
}

/// Layar 09 — Tentang & Atribusi (`09-Tentang-Atribusi`).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// Daftar komponen terbuka & lisensi disinkronkan dengan `docs/COMPONENTS.md`.
  static const List<_ComponentLicense> _licenses = <_ComponentLicense>[
    _ComponentLicense(
      name: 'OpenStreetMap Tiles & Data',
      version: 'tile.openstreetmap.org',
      license: 'ODbL 1.0',
      source: 'openstreetmap.org/copyright',
    ),
    _ComponentLicense(
      name: 'Font Inter',
      version: '4.1',
      license: 'SIL Open Font License 1.1',
      source: 'rsms/inter (aset lokal)',
    ),
    _ComponentLicense(
      name: 'flutter_riverpod',
      version: '3.3.1',
      license: 'MIT',
      source: 'pub.dev/packages/flutter_riverpod',
    ),
    _ComponentLicense(
      name: 'go_router',
      version: '17.2.0',
      license: 'BSD-3-Clause',
      source: 'pub.dev/packages/go_router',
    ),
    _ComponentLicense(
      name: 'dio',
      version: '5.9.2',
      license: 'MIT',
      source: 'pub.dev/packages/dio',
    ),
    _ComponentLicense(
      name: 'flutter_map',
      version: '8.4.0',
      license: 'BSD-3-Clause',
      source: 'pub.dev/packages/flutter_map',
    ),
    _ComponentLicense(
      name: 'latlong2',
      version: '0.9.1',
      license: 'Apache-2.0',
      source: 'pub.dev/packages/latlong2',
    ),
    _ComponentLicense(
      name: 'geolocator',
      version: '14.2.0',
      license: 'MIT',
      source: 'pub.dev/packages/geolocator',
    ),
    _ComponentLicense(
      name: 'image_picker',
      version: '1.2.1',
      license: 'Apache-2.0',
      source: 'pub.dev/packages/image_picker',
    ),
    _ComponentLicense(
      name: 'flutter_secure_storage',
      version: '10.0.0',
      license: 'BSD-3-Clause',
      source: 'pub.dev/packages/flutter_secure_storage',
    ),
    _ComponentLicense(
      name: 'shared_preferences',
      version: '2.5.5',
      license: 'BSD-3-Clause',
      source: 'pub.dev/packages/shared_preferences',
    ),
    _ComponentLicense(
      name: 'material_ui',
      version: '0.0.1-dev.22',
      license: 'BSD-3-Clause',
      source: 'pub.dev/packages/material_ui',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang & Atribusi')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.s4),
            children: [
              const DisclaimerBanner(compact: false),
              const SizedBox(height: AppSpacing.s4),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bukan Kanal Resmi PVMBG / Pemerintah',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      const Text(ComplianceConstants.independentIdentityNote),
                      const SizedBox(height: AppSpacing.s2),
                      const Text(
                        'Aplikasi SIGAP-Posko bukan kanal peringatan resmi PVMBG, '
                        'Badan Geologi, Kementerian ESDM, maupun BNPB/BPBD. '
                        'Selalu ikuti arahan resmi otoritas kebencanaan setempat.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s3),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sumber Data & Atribusi',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      const AttributionBadge.magma(),
                      const SizedBox(height: AppSpacing.s2),
                      const AttributionBadge.osm(),
                      const SizedBox(height: AppSpacing.s3),
                      Text(
                        'Status Verifikasi Relawan',
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        ComplianceConstants.volunteerStatusNote,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s3),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lisensi Komponen & Sumber Terbuka (COMPONENTS.md)',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      for (final item in _licenses)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.s2,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.name} (${item.version})',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s1),
                              Wrap(
                                spacing: AppSpacing.s2,
                                runSpacing: AppSpacing.s1,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(item.license),
                                  ),
                                  Text(
                                    item.source,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.s3),
                      OutlinedButton.icon(
                        onPressed: () {
                          showLicensePage(
                            context: context,
                            applicationName: 'SIGAP-Posko',
                            applicationLegalese:
                                'Aplikasi kesiapsiagaan komunitas independen — bukan kanal peringatan resmi PVMBG.',
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppSpacing.minTouchTarget,
                          ),
                        ),
                        icon: const Icon(
                          Icons.description_outlined,
                          semanticLabel: 'Lisensi paket Flutter',
                        ),
                        label: const Text('Lihat Semua Lisensi Paket Flutter'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
