import '../../../core/compliance/freshness_badge.dart';

/// Satu item status aktivitas geologi dari MAGMA Indonesia, PVMBG.
///
/// Teks [rawText] ditampilkan apa adanya tanpa skala atau tafsir risiko sendiri.
class MagmaStatusItem {
  const MagmaStatusItem({
    required this.id,
    required this.source,
    required this.issuedAt,
    required this.fetchedAt,
    required this.freshness,
    required this.rawText,
    required this.name,
    required this.hazardType,
    required this.region,
    required this.lat,
    required this.lng,
    required this.isSample,
    this.sampleLabel,
  });

  final String id;
  final String source;
  final DateTime issuedAt;
  final DateTime fetchedAt;
  final DataFreshness freshness;
  final String rawText;
  final String name;
  final String hazardType;
  final String region;
  final double lat;
  final double lng;
  final bool isSample;
  final String? sampleLabel;
}

class MagmaStatusFeed {
  const MagmaStatusFeed({
    required this.mode,
    required this.disclaimer,
    required this.fetchedAt,
    required this.items,
    this.isFromCache = false,
    this.clientFreshness = DataFreshness.fresh,
  });

  final String mode;
  final String disclaimer;
  final DateTime fetchedAt;
  final List<MagmaStatusItem> items;
  final bool isFromCache;
  final DataFreshness clientFreshness;
}
