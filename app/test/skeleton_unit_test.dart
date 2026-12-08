import 'package:flutter_test/flutter_test.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';
import 'package:sigap_posko/core/compliance/freshness_badge.dart';
import 'package:sigap_posko/core/config/app_config.dart';
import 'package:sigap_posko/core/theme/point_status_tokens.dart';
import 'package:sigap_posko/features/magma_status/data/mock_magma_repository.dart';
import 'package:sigap_posko/features/points/data/mock_points_repository.dart';

void main() {
  group('App skeleton unit tests', () {
    test('AppConfig defaults to mock mode with non-secret local base URL', () {
      final config = AppConfig.fromEnvironment();
      expect(config.useMock, isTrue);
      expect(config.apiBaseUrl, contains('/api/v1'));
    });

    test('PointStatusTokens distinguishes community vs verified non-color attributes',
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
      const repo = MockPointsRepository();
      final result = await repo.listPoints();

      expect(result.communitySummary.count, equals(1));
      expect(result.verifiedSummary.count, equals(1));
      expect(result.communitySummary.totalCapacity, greaterThan(0));
      expect(result.verifiedSummary.totalCapacity, greaterThan(0));
    });
  });
}
