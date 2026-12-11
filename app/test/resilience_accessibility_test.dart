import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/core/config/app_config.dart';
import 'package:sigap_posko/core/theme/app_theme.dart';
import 'package:sigap_posko/features/about/presentation/about_screen.dart';
import 'package:sigap_posko/features/auth/data/auth_providers.dart';
import 'package:sigap_posko/features/auth/domain/auth_models.dart';
import 'package:sigap_posko/features/checklist/presentation/checklist_screen.dart';
import 'package:sigap_posko/features/magma_status/data/magma_providers.dart';
import 'package:sigap_posko/features/magma_status/domain/magma_repository.dart';
import 'package:sigap_posko/features/magma_status/domain/magma_status_item.dart';
import 'package:sigap_posko/features/magma_status/presentation/beranda_screen.dart';
import 'package:sigap_posko/features/points/domain/assembly_point.dart';
import 'package:sigap_posko/features/posko/data/posko_providers.dart';
import 'package:sigap_posko/features/posko/domain/posko_models.dart';
import 'package:sigap_posko/features/posko/domain/posko_repository.dart';
import 'package:sigap_posko/features/posko/presentation/posko_screen.dart';
import 'package:sigap_posko/features/validator/data/mock_validator_repository.dart';
import 'package:sigap_posko/features/validator/data/validator_providers.dart';
import 'package:sigap_posko/features/validator/presentation/validator_screen.dart';

class _OfflineMagmaRepository implements MagmaRepository {
  @override
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/magma/status'),
      type: DioExceptionType.connectionError,
    );
  }
}

class _RateLimitedPoskoRepository implements PoskoRepository {
  @override
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/posko/$poskoId/logistics'),
      response: Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/posko/$poskoId/logistics'),
        statusCode: 429,
        data: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'RATE_LIMITED',
            'message': 'Too many requests',
          },
        },
      ),
      type: DioExceptionType.badResponse,
    );
  }

  @override
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId) async => const [];

  @override
  Future<List<PoskoLogisticItem>> updateLogistics(
    String poskoId,
    List<PoskoLogisticItem> items,
  ) async =>
      items;

  @override
  Future<List<PoskoShiftItem>> updateShifts(
    String poskoId,
    List<PoskoShiftItem> shifts,
  ) async =>
      shifts;
}

class _ExpiredTokenValidatorRepository extends MockValidatorRepository {
  @override
  Future<List<AssemblyPoint>> fetchQueue() async {
    throw DioException(
      requestOptions: RequestOptions(path: '/validator/queue'),
      response: Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/validator/queue'),
        statusCode: 401,
        data: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'TOKEN_EXPIRED',
            'message': 'Token kedaluwarsa',
          },
        },
      ),
      type: DioExceptionType.badResponse,
    );
  }
}

class _ValidatorAuthController extends AuthSessionController {
  @override
  AuthSessionState build() => const AuthSessionState.authenticated(
        UserProfile(
          id: 'usr-val-1',
          email: 'validator@sigap-posko.org',
          fullName: 'Validator Sleman',
          role: UserRole.validator,
          scopes: <ValidatorScopeItem>[
            ValidatorScopeItem(
              regionCode: '34.04',
              regionName: 'Kabupaten Sleman',
            ),
          ],
        ),
      );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Resilience tests (offline, 429, expired token)', () {
    testWidgets('Beranda shows Mode data contoh when USE_MOCK=true',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(
                useMock: true,
                apiBaseUrl: 'http://localhost:8000/api/v1',
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const BerandaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Mode data contoh'), findsOneWidget);
    });

    testWidgets('Beranda handles unreachable backend cleanly without crash',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            magmaRepositoryProvider.overrideWithValue(_OfflineMagmaRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const BerandaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('PoskoScreen handles 429 RATE_LIMITED cleanly without crash',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            poskoRepositoryProvider
                .overrideWithValue(_RateLimitedPoskoRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const PoskoScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Terlalu banyak permintaan dalam waktu singkat. Mohon tunggu sebentar sebelum mencoba lagi.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ValidatorScreen handles 401 expired token with clear message and Masuk Ulang',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionProvider.overrideWith(_ValidatorAuthController.new),
            validatorRepositoryProvider
                .overrideWithValue(_ExpiredTokenValidatorRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ValidatorScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Sesi masuk Anda diperlukan atau telah berakhir. Silakan masuk kembali.',
        ),
        findsOneWidget,
      );
      expect(find.text('Masuk Ulang'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Accessibility tests (text scale 1.3, touch targets, license page)', () {
    Future<void> pumpAtTextScale13(
      WidgetTester tester,
      Widget child, {
      List<dynamic> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.3),
            ),
            child: MaterialApp(
              theme: AppTheme.light(),
              home: child,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Beranda renders without overflow at text scale 1.3',
        (tester) async {
      await pumpAtTextScale13(tester, const BerandaScreen());
      expect(tester.takeException(), isNull);
    });

    testWidgets('Checklist renders without overflow at text scale 1.3',
        (tester) async {
      await pumpAtTextScale13(tester, const ChecklistScreen());
      expect(find.text('Gempa & Tsunami'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Posko renders without overflow at text scale 1.3',
        (tester) async {
      await pumpAtTextScale13(tester, const PoskoScreen());
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'AboutScreen renders without overflow at text scale 1.3 and exposes Flutter license page',
        (tester) async {
      await pumpAtTextScale13(tester, const AboutScreen());
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.text('Lihat Semua Lisensi Paket Flutter'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lihat Semua Lisensi Paket Flutter'), findsOneWidget);
    });
  });
}
