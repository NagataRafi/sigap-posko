import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';
import 'package:sigap_posko/core/theme/app_theme.dart';
import 'package:sigap_posko/features/about/presentation/about_screen.dart';
import 'package:sigap_posko/features/auth/data/auth_providers.dart';
import 'package:sigap_posko/features/auth/domain/auth_models.dart';
import 'package:sigap_posko/features/checklist/presentation/checklist_screen.dart';
import 'package:sigap_posko/features/posko/data/mock_posko_repository.dart';
import 'package:sigap_posko/features/posko/data/posko_providers.dart';
import 'package:sigap_posko/features/posko/presentation/posko_screen.dart';
import 'package:sigap_posko/features/validator/data/mock_validator_repository.dart';
import 'package:sigap_posko/features/validator/data/validator_providers.dart';
import 'package:sigap_posko/features/validator/domain/validator_models.dart';
import 'package:sigap_posko/features/validator/presentation/validator_screen.dart';

class _WargaAuthController extends AuthSessionController {
  @override
  AuthSessionState build() => const AuthSessionState.authenticated(
        UserProfile(
          id: 'usr-warga-1',
          email: 'warga@sigap-posko.org',
          fullName: 'Warga Demo',
          role: UserRole.warga,
        ),
      );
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

class _FailingApproveValidatorRepository extends MockValidatorRepository {
  _FailingApproveValidatorRepository(this.statusCode, {this.code});

  final int statusCode;
  final String? code;

  @override
  Future<void> approvePoint(
    String pointId, {
    required ValidatorApprovalChecklist checklist,
    String? notes,
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/validator/points/$pointId/approve'),
      response: Response<Map<String, dynamic>>(
        requestOptions:
            RequestOptions(path: '/validator/points/$pointId/approve'),
        statusCode: statusCode,
        data: <String, dynamic>{
          'error': <String, dynamic>{
            if (code != null) 'code': code,
            'message': 'error',
          },
        },
      ),
      type: DioExceptionType.badResponse,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Fase 3 widget tests', () {
    testWidgets('ValidatorScreen redirects warga to validator request notice',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionProvider.overrideWith(_WargaAuthController.new),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ValidatorScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akses Khusus Validator'), findsOneWidget);
      expect(find.text('Ajukan Peran Validator'), findsOneWidget);
    });

    testWidgets(
      'ValidatorScreen supports 6-item checklist approval, reports, and audit tabs',
      (tester) async {
        final mockRepo = MockValidatorRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(_ValidatorAuthController.new),
              validatorRepositoryProvider.overrideWithValue(mockRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ValidatorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Kabupaten Sleman (34.04)'), findsOneWidget);
        expect(find.text('Lapangan SMPN 2 Pakem'), findsWidgets);
        expect(
          find.text('Checklist Verifikasi Fisik (6 Butir Wajib)'),
          findsOneWidget,
        );

        // Tekan Setujui -> konfirmasi dialog
        await tester.ensureVisible(find.text('Setujui'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Setujui'));
        await tester.pumpAndSettle();

        expect(find.text('Konfirmasi Persetujuan'), findsOneWidget);
        await tester.tap(find.text('Ya, Setujui'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('disetujui sebagai Terverifikasi Relawan'),
          findsOneWidget,
        );

        // Buka tab Laporan Kondisi
        await tester.tap(find.text('Laporan'));
        await tester.pumpAndSettle();
        expect(find.text('Rambu / papan petunjuk pudar'), findsOneWidget);

        // Buka tab Riwayat Audit
        await tester.tap(find.text('Audit'));
        await tester.pumpAndSettle();
        expect(find.text('Disetujui Relawan'), findsWidgets);
      },
    );

    testWidgets('ValidatorScreen handles 403 OUT_OF_REGION_SCOPE on approve',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionProvider.overrideWith(_ValidatorAuthController.new),
            validatorRepositoryProvider.overrideWithValue(
              _FailingApproveValidatorRepository(
                403,
                code: 'OUT_OF_REGION_SCOPE',
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ValidatorScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Setujui'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Setujui'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ya, Setujui'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Akses ditolak: titik ini berada di luar cakupan wilayah validator Anda.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ValidatorScreen handles 429 RATE_LIMITED on approve',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionProvider.overrideWith(_ValidatorAuthController.new),
            validatorRepositoryProvider.overrideWithValue(
              _FailingApproveValidatorRepository(429, code: 'RATE_LIMITED'),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ValidatorScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Setujui'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Setujui'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ya, Setujui'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Terlalu banyak permintaan dalam waktu singkat. Mohon tunggu sebentar sebelum mencoba lagi.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'ChecklistScreen displays hazard tabs, MAGMA attribution, vulnerable filters, and local progress',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const ChecklistScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Erupsi'), findsOneWidget);
        expect(find.text('Gempa & Tsunami'), findsOneWidget);
        expect(find.text('Longsor'), findsOneWidget);
        expect(find.textContaining('Sumber:'), findsWidgets);
        expect(
          find.textContaining(ComplianceConstants.magmaAttribution),
          findsOneWidget,
        );
        expect(find.text('Progres Kesiapsiagaan Lokal: 0 / 4'), findsOneWidget);

        // Centang item pertama -> progres lokal berubah jadi 1 / 4
        await tester.tap(find.byType(CheckboxListTile).first);
        await tester.pumpAndSettle();
        expect(find.text('Progres Kesiapsiagaan Lokal: 1 / 4'), findsOneWidget);

        // Filter kelompok rentan: Balita
        await tester.tap(find.widgetWithText(FilterChip, 'Balita'));
        await tester.pumpAndSettle();
        expect(find.text('Progres Kesiapsiagaan Lokal: 1 / 2'), findsOneWidget);
      },
    );

    testWidgets(
      'PoskoScreen displays logistics & shifts and supports manual GET/PUT updates',
      (tester) async {
        final mockPosko = MockPoskoRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              poskoRepositoryProvider.overrideWithValue(mockPosko),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const PoskoScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Masker Medis / N95'), findsOneWidget);
        expect(find.text('Air Bersih'), findsOneWidget);
        expect(find.text('Obat Dasar & P3K'), findsOneWidget);
        expect(find.text('Alat Komunikasi (HT / Radio)'), findsOneWidget);

        // Tambah logistik baru via dialog -> PUT
        await tester.tap(find.text('Tambah Logistik'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(
            TextField,
            'Nama Barang (mis. Masker, Air, Obat)',
          ),
          'Selimut Hangat',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(find.text('Selimut Hangat'), findsOneWidget);

        // Pindah ke tab Jadwal Piket & tambah piket baru -> PUT
        await tester.tap(find.text('Jadwal Piket'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Piket Pagi'), findsOneWidget);

        await tester.tap(find.text('Tambah Piket'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Nama Relawan'),
          'Relawan C',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Relawan C'), findsOneWidget);
      },
    );

    testWidgets(
      'AboutScreen renders disclaimer, non-official PVMBG note, and COMPONENTS.md licenses',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: const AboutScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Bukan Kanal Resmi PVMBG / Pemerintah'),
          findsOneWidget,
        );
        expect(
          find.textContaining(ComplianceConstants.magmaAttribution),
          findsAtLeastNWidgets(1),
        );
        expect(find.text(ComplianceConstants.osmAttribution), findsOneWidget);
        await tester.drag(find.byType(ListView).first, const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.text('ODbL 1.0'), findsOneWidget);
      },
    );
  });
}
