import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';
import 'package:sigap_posko/core/theme/app_theme.dart';
import 'package:sigap_posko/features/auth/data/auth_providers.dart';
import 'package:sigap_posko/features/auth/domain/auth_models.dart';
import 'package:sigap_posko/features/map/presentation/map_screen.dart';
import 'package:sigap_posko/features/map/presentation/osm_map_widget.dart';
import 'package:sigap_posko/features/points/data/mock_points_repository.dart';
import 'package:sigap_posko/features/points/data/points_providers.dart';
import 'package:sigap_posko/features/points/domain/assembly_point.dart';
import 'package:sigap_posko/features/points/presentation/add_point_screen.dart';
import 'package:sigap_posko/features/points/presentation/point_detail_screen.dart';

class _AuthenticatedAuthController extends AuthSessionController {
  @override
  AuthSessionState build() => const AuthSessionState.authenticated(
        UserProfile(
          id: 'usr-test-1',
          email: 'warga@sigap-posko.org',
          fullName: 'Warga Test',
          role: UserRole.warga,
        ),
      );
}

class _FakePhotoPicker extends PointPhotoPicker {
  _FakePhotoPicker(this.result);

  final PickedPhotoData? result;

  @override
  Future<PickedPhotoData?> pickImage(ImageSource source) async => result;
}

class _FailingReportPointsRepository extends MockPointsRepository {
  _FailingReportPointsRepository(this.statusCode, {this.code});

  final int statusCode;
  final String? code;

  @override
  Future<PointReport> createReport(
    String pointId, {
    required PointReportType type,
    String? note,
    String? photo,
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/points/$pointId/reports'),
      response: Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/points/$pointId/reports'),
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

  group('Fase 2 Map & Points widget tests', () {
    testWidgets(
      'MapScreen renders OSM attribution, markers, filters, and bottom sheet',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              pointsRepositoryProvider
                  .overrideWithValue(MockPointsRepository()),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const MapScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text(ComplianceConstants.osmAttribution), findsOneWidget);
        expect(find.textContaining('Bukan kanal peringatan resmi'), findsOneWidget);
        expect(find.byType(PointMapMarker), findsNWidgets(2));

        // Ketuk marker pertama -> tampil bottom sheet dengan tombol Rute & Detail
        await tester.tap(find.byType(PointMapMarker).first);
        await tester.pumpAndSettle();

        expect(find.text('Rute'), findsOneWidget);
        expect(find.text('Detail'), findsOneWidget);

        // Filter ke Usulan Komunitas -> hanya 1 marker yang tampil
        await tester.tap(find.widgetWithText(FilterChip, 'Usulan Komunitas'));
        await tester.pumpAndSettle();
        expect(find.byType(PointMapMarker), findsOneWidget);
      },
    );

    testWidgets(
      'PointDetailScreen displays route modes and handles 403/429 on report',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              authSessionProvider.overrideWith(_AuthenticatedAuthController.new),
              pointsRepositoryProvider.overrideWithValue(
                _FailingReportPointsRepository(
                  403,
                  code: 'OUT_OF_REGION_SCOPE',
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const PointDetailScreen(
                pointId: '22222222-2222-4222-8222-222222222201',
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Balai Desa Pakembinangun'), findsOneWidget);
        expect(find.text('Jalan Kaki'), findsOneWidget);
        expect(find.text('Kendaraan'), findsOneWidget);

        // Ganti mode ke Kendaraan
        await tester.tap(find.text('Kendaraan'));
        await tester.pumpAndSettle();

        // Buka dialog laporan kondisi titik dan uji error 403 OUT_OF_REGION_SCOPE
        await tester.scrollUntilVisible(
          find.text('Lapor Kondisi Titik'),
          300,
        );
        await tester.tap(find.text('Lapor Kondisi Titik'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Kirim Laporan'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Akses ditolak: titik ini berada di luar cakupan wilayah validator Anda.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PointDetailScreen shows Indonesian 429 rate-limit message on report',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              authSessionProvider.overrideWith(_AuthenticatedAuthController.new),
              pointsRepositoryProvider.overrideWithValue(
                _FailingReportPointsRepository(429, code: 'RATE_LIMITED'),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const PointDetailScreen(
                pointId: '22222222-2222-4222-8222-222222222201',
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Lapor Kondisi Titik'),
          300,
        );
        await tester.tap(find.text('Lapor Kondisi Titik'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Kirim Laporan'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Terlalu banyak permintaan dalam waktu singkat. Mohon tunggu sebentar sebelum mencoba lagi.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AddPointScreen completes 5-step flow and validates client photo rules',
      (tester) async {
        // Uji helper validasi klien untuk foto tidak valid & valid
        expect(
          validatePointPhotoClient(
            PickedPhotoData(bytes: Uint8List(10), filename: 'dokumen.pdf'),
          ),
          contains('JPG, JPEG, atau PNG'),
        );
        expect(
          validatePointPhotoClient(
            PickedPhotoData(
              bytes: Uint8List(kMaxPointPhotoBytes + 1),
              filename: 'besar.jpg',
            ),
          ),
          contains('melebihi 5 MB'),
        );
        expect(
          validatePointPhotoClient(
            PickedPhotoData(bytes: Uint8List(1024), filename: 'lokasi.jpg'),
          ),
          isNull,
        );

        final fakeRepo = MockPointsRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              authSessionProvider.overrideWith(_AuthenticatedAuthController.new),
              pointsRepositoryProvider.overrideWithValue(fakeRepo),
              pointPhotoPickerProvider.overrideWithValue(
                _FakePhotoPicker(
                  PickedPhotoData(
                    bytes: Uint8List(1024),
                    filename: 'posko.jpg',
                  ),
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const AddPointScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Langkah 1: Lokasi
        expect(find.textContaining('Langkah 1 dari 5'), findsOneWidget);
        await tester.tap(find.text('Lanjut'));
        await tester.pumpAndSettle();

        // Langkah 2: Kategori & Kapasitas
        expect(find.textContaining('Langkah 2 dari 5'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Nama Titik Kumpul *'),
          'Balai Dusun Kaliurang',
        );
        await tester.tap(find.text('Lanjut'));
        await tester.pumpAndSettle();

        // Langkah 3: Fasilitas
        expect(find.textContaining('Langkah 3 dari 5'), findsOneWidget);
        await tester.tap(find.text('Lanjut'));
        await tester.pumpAndSettle();

        // Langkah 4: Foto Lokasi
        expect(find.textContaining('Langkah 4 dari 5'), findsOneWidget);
        await tester.tap(find.text('Pilih dari Galeri'));
        await tester.pumpAndSettle();
        expect(find.text('posko.jpg'), findsOneWidget);
        await tester.tap(find.text('Lanjut'));
        await tester.pumpAndSettle();

        // Langkah 5: Ringkasan & Kirim
        expect(find.textContaining('Langkah 5 dari 5'), findsOneWidget);
        expect(
          find.text('Usulan Komunitas (Menunggu Verifikasi)'),
          findsOneWidget,
        );
        expect(find.text('Balai Dusun Kaliurang'), findsOneWidget);
      },
    );
  });
}
