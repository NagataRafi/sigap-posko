/// Definisi satu lapisan bahaya WMS dari MAGMA Indonesia / PVMBG (`wms 1.1.1`).
class WmsHazardLayer {
  const WmsHazardLayer({
    required this.layerName,
    required this.title,
    this.isMonthlyForecast = false,
  });

  /// Nama layer WMS persis apa adanya pada workspace `pmbgi`.
  final String layerName;

  /// Nama tampilan manusiawi yang tetap menampilkan kode layer apa adanya.
  final String title;

  /// Menandai layer prakiraan bulanan yang mungkin belum terbit untuk bulan berjalan.
  final bool isMonthlyForecast;

  String buildLegendUrl(String wmsQueryBaseUrl) {
    final prefix = wmsQueryBaseUrl.contains('?')
        ? wmsQueryBaseUrl
        : '$wmsQueryBaseUrl?';
    return '${prefix}service=WMS&request=GetLegendGraphic&format=image/png'
        '&version=1.1.1&layer=${Uri.encodeQueryComponent(layerName)}';
  }
}

/// Membangun daftar lapisan bahaya WMS `pmbgi` (tanpa GetCapabilities).
List<WmsHazardLayer> buildMagmaWmsHazardLayers([DateTime? now]) {
  final date = now ?? DateTime.now();
  // Bulan tanpa nol di depan (1..12) sesuai kontrak layer pmbgi:prakiraan_{tahun}_{bulan}.
  final forecastLayer = 'pmbgi:prakiraan_${date.year}_${date.month}';

  return <WmsHazardLayer>[
    const WmsHazardLayer(
      layerName: 'pmbgi:KRB_GA_2023_KSP',
      title: 'KRB Gunungapi',
    ),
    const WmsHazardLayer(
      layerName: 'pmbgi:ga_rek',
      title: 'Zona Rekomendasi Gunungapi',
    ),
    const WmsHazardLayer(
      layerName: 'pmbgi:zkgt_indonesia',
      title: 'Zona Kerentanan Gerakan Tanah Indonesia',
    ),
    const WmsHazardLayer(
      layerName: 'pmbgi:krb_gempa_bumi_indonesia',
      title: 'KRB Gempa Bumi Indonesia',
    ),
    const WmsHazardLayer(
      layerName: 'pmbgi:krb_tsunami_indonesia',
      title: 'KRB Tsunami Indonesia',
    ),
    const WmsHazardLayer(
      layerName: 'pmbgi:peta_potensi_tsunami_indonesia',
      title: 'Peta Potensi Tsunami Indonesia',
    ),
    WmsHazardLayer(
      layerName: forecastLayer,
      title: 'Prakiraan Gerakan Tanah ${date.month}/${date.year}',
      isMonthlyForecast: true,
    ),
  ];
}
