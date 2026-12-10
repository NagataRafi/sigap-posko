import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';
import 'package:sigap_posko/core/compliance/freshness_badge.dart';
import 'package:sigap_posko/core/config/app_config.dart';
import 'package:sigap_posko/core/network/api_error.dart';
import 'package:sigap_posko/core/network/local_cache.dart';
import 'package:sigap_posko/core/network/offline_home_cache.dart';
import 'package:sigap_posko/core/network/token_storage.dart';
import 'package:sigap_posko/core/theme/point_status_tokens.dart';
import 'package:sigap_posko/features/auth/data/mock_auth_repository.dart';
import 'package:sigap_posko/features/auth/domain/auth_models.dart';
import 'package:sigap_posko/features/magma_status/data/mock_magma_repository.dart';
import 'package:sigap_posko/features/magma_status/domain/magma_status_item.dart';
import 'package:sigap_posko/features/points/data/mock_points_repository.dart';
import 'package:sigap_posko/features/points/domain/assembly_point.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> clearAccessToken() async => _token = null;

  @override
  Future<String?> readAccessToken() async => _token;

  @override
  Future<void> writeAccessToken(String token) async => _token = token;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Fase 1 unit tests', () {
    test('AppConfig defaults to mock mode with non-secret local base URL', () {
      final config = AppConfig.fromEnvironment();
      expect(config.useMock, isTrue);
      expect(config.apiBaseUrl, contains('/api/v1'));
    });

    test(
        'PointStatusTokens distinguishes community vs verified non-color attributes',
        () {
      const tokens = PointStatusTokens.light;
      expect(tokens.community.label, equals('Usulan Komunitas'));
      expect(tokens.community.borderPattern, equals(PointBorderPattern.dashed));
      expect(tokens.verified.label, equals('Terverifikasi Relawan'));
      expect(tokens.verified.borderPattern, equals(PointBorderPattern.solid));
      expect(
        tokens.verified.label.toLowerCase(),
        isNot(contains('resmi')),
      );
    });

    test('MockMagmaRepository returns attributed sample items with freshness',
        () async {
      const repo = MockMagmaRepository();
      final feed = await repo.fetchStatuses();

      expect(feed.mode, equals('mock'));
      expect(feed.items, isNotEmpty);
      expect(
        feed.items.first.source,
        equals(ComplianceConstants.magmaAttribution),
      );
      expect(feed.items.first.isSample, isTrue);
      expect(feed.items.first.freshness, equals(DataFreshness.fresh));
    });

    test('MockPointsRepository separates community and verified summaries',
        () async {
      final repo = MockPointsRepository();
      final result = await repo.listPoints();

      expect(result.communitySummary.count, equals(1));
      expect(result.verifiedSummary.count, equals(1));
      expect(result.communitySummary.totalCapacity, greaterThan(0));
      expect(result.verifiedSummary.totalCapacity, greaterThan(0));
    });

    test('ApiException maps 401, 403 OUT_OF_REGION_SCOPE, 422, and 429', () {
      const err401 = ApiException(code: 'UNAUTHORIZED', message: '', statusCode: 401);
      const err403 = ApiException(
        code: 'OUT_OF_REGION_SCOPE',
        message: '',
        statusCode: 403,
      );
      const err422 = ApiException(
        code: 'VALIDATION_ERROR',
        message: 'field checklist wajib',
        statusCode: 422,
      );
      const err429 = ApiException(code: 'RATE_LIMITED', message: '', statusCode: 429);

      expect(err401.userFriendlyMessage, contains('Sesi masuk'));
      expect(err403.userFriendlyMessage, contains('cakupan wilayah'));
      expect(err422.userFriendlyMessage, contains('checklist wajib'));
      expect(err429.userFriendlyMessage, contains('Terlalu banyak permintaan'));
    });

    test('OfflineHomeCache computes client freshness and marks >24h as stale',
        () async {
      final cache = OfflineHomeCache(const LocalCache());
      final oldTime = DateTime.utc(2026, 12, 1, 8, 0);
      await cache.saveMagmaFeed(
        MagmaStatusFeed(
          mode: 'real',
          disclaimer: ComplianceConstants.disclaimerFull,
          fetchedAt: oldTime,
          items: <MagmaStatusItem>[
            MagmaStatusItem(
              id: 'm1',
              source: ComplianceConstants.magmaAttribution,
              issuedAt: oldTime,
              fetchedAt: oldTime,
              freshness: DataFreshness.fresh,
              rawText: 'Gunung Merapi — Siaga',
              name: 'Gunung Merapi',
              hazardType: 'gunung_api',
              region: 'DIY',
              lat: -7.54,
              lng: 110.44,
              isSample: false,
            ),
          ],
        ),
      );

      final loaded = await cache.readMagmaFeed(
        now: oldTime.add(const Duration(hours: 25)),
      );
      expect(loaded, isNotNull);
      expect(loaded!.isFromCache, isTrue);
      expect(loaded.clientFreshness, equals(DataFreshness.stale));
      expect(loaded.items.first.freshness, equals(DataFreshness.stale));
    });

    test('MockAuthRepository register always assigns warga and supports validator request',
        () async {
      final repo = MockAuthRepository(_InMemoryTokenStorage());
      final session = await repo.register(
        email: 'warga.tes@sigap-posko.org',
        password: 'PasswordAman123!',
        fullName: 'Warga Tes',
      );
      expect(session.user.role, equals(UserRole.warga));

      final req = await repo.submitValidatorRequest(
        regionCode: '34.04',
        regionName: 'Kabupaten Sleman',
        organization: 'FPRB Pakem',
        documentProofUrl: 'https://docs.sigap-posko.org/surat.pdf',
      );
      expect(req.status, equals(ValidatorRequestStatus.pending));
      expect(req.regionCode, equals('34.04'));
    });

    test('OfflineHomeCache stores and reloads point detail with client freshness',
        () async {
      final cache = OfflineHomeCache(LocalCache());
      final fetchedAt = DateTime.utc(2026, 12, 10, 10, 0);
      final sample = AssemblyPoint(
        id: 'pt-merapi-01',
        name: 'Lapangan Balai Desa Pakembinangun',
        status: AssemblyPointStatus.verified,
        category: 'lapangan',
        capacity: 500,
        hasWater: true,
        hasSanitation: true,
        isDisabilityAccessible: true,
        lat: -7.6525,
        lng: 110.4215,
        fetchedAt: fetchedAt,
      );

      await cache.savePointDetail(sample);

      final freshLoaded = await cache.readPointDetail(
        'pt-merapi-01',
        now: fetchedAt.add(const Duration(minutes: 10)),
      );
      expect(freshLoaded, isNotNull);
      expect(freshLoaded!.isFromCache, isTrue);
      expect(freshLoaded.clientFreshness, equals(DataFreshness.cache));

      final staleLoaded = await cache.readPointDetail(
        'pt-merapi-01',
        now: fetchedAt.add(const Duration(hours: 25)),
      );
      expect(staleLoaded, isNotNull);
      expect(staleLoaded!.clientFreshness, equals(DataFreshness.stale));
    });
  });
}
