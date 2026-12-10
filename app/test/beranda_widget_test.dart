import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/app.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';
import 'package:sigap_posko/core/compliance/freshness_badge.dart';
import 'package:sigap_posko/core/network/api_error.dart';
import 'package:sigap_posko/features/magma_status/data/magma_providers.dart';
import 'package:sigap_posko/features/magma_status/domain/magma_repository.dart';
import 'package:sigap_posko/features/magma_status/domain/magma_status_item.dart';

class _ErrorMagmaRepo implements MagmaRepository {
  const _ErrorMagmaRepo(this.error);
  final ApiException error;

  @override
  Future<MagmaStatusFeed> fetchStatuses({String? hazardType, String? region}) {
    return Future<MagmaStatusFeed>.error(error);
  }
}

class _StaleCacheMagmaRepo implements MagmaRepository {
  const _StaleCacheMagmaRepo();

  @override
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  }) async {
    final oldTime =
        DateTime.now().toUtc().subtract(const Duration(hours: 30));
    return MagmaStatusFeed(
      mode: 'cache',
      disclaimer: ComplianceConstants.disclaimerFull,
      fetchedAt: oldTime,
      isFromCache: true,
      clientFreshness: DataFreshness.stale,
      items: <MagmaStatusItem>[
        MagmaStatusItem(
          id: 'stale-1',
          source: ComplianceConstants.magmaAttribution,
          issuedAt: oldTime,
          fetchedAt: oldTime,
          freshness: DataFreshness.stale,
          rawText: 'Gunung Merapi — Data tersimpan lebih dari 24 jam.',
          name: 'Gunung Merapi',
          hazardType: 'gunung_api',
          region: 'DI Yogyakarta',
          lat: -7.54,
          lng: 110.44,
          isSample: false,
        ),
      ],
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      'Beranda mock renders compliance widgets, sample MAGMA, nearest points, and 4 nav tabs',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: SigapPoskoApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Banner disclaimer permanen
    expect(
      find.textContaining(ComplianceConstants.disclaimerShort),
      findsWidgets,
    );

    // Data mock MAGMA beserta atribusi, kesegaran, & label Data contoh
    expect(find.text('Gunung Merapi'), findsOneWidget);
    expect(
      find.textContaining(ComplianceConstants.magmaAttribution),
      findsWidgets,
    );
    expect(find.text('Terbaru'), findsOneWidget);
    expect(find.text('Data contoh'), findsWidgets);

    // Titik kumpul terdekat & dua status
    await tester.scrollUntilVisible(
      find.text('Balai Desa Pakembinangun'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Balai Desa Pakembinangun'), findsOneWidget);
    expect(find.text('Terverifikasi Relawan'), findsWidgets);
    expect(find.text('Usulan Komunitas'), findsWidgets);

    // Bottom navigation 4 item: Beranda, Peta, Checklist, Posko
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Beranda'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Peta'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Checklist'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Posko'),
      ),
      findsOneWidget,
    );

    // Tapping Usulkan Titik saat belum login mengarahkan ke layar Masuk / Daftar
    await tester.scrollUntilVisible(
      find.text('Usulkan Titik'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Usulkan Titik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usulkan Titik'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk / Daftar'), findsOneWidget);
  });

  testWidgets('Beranda renders clear Indonesian error on 429 RATE_LIMITED',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          magmaRepositoryProvider.overrideWithValue(
            const _ErrorMagmaRepo(
              ApiException(
                code: 'RATE_LIMITED',
                message: 'Too many requests',
                statusCode: 429,
              ),
            ),
          ),
        ],
        child: const SigapPoskoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gagal Memuat Data'), findsOneWidget);
    expect(
      find.textContaining('Terlalu banyak permintaan'),
      findsOneWidget,
    );
    expect(find.text('Coba Muat Ulang'), findsOneWidget);
    expect(find.text('Buka Checklist Offline'), findsOneWidget);
  });

  testWidgets('Beranda never shows stale offline cache as Terbaru',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          magmaRepositoryProvider.overrideWithValue(
            const _StaleCacheMagmaRepo(),
          ),
        ],
        child: const SigapPoskoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Data Cache Kedaluwarsa (> 24 jam)'), findsOneWidget);
    expect(find.text('Kedaluwarsa'), findsOneWidget);
    expect(find.text('Terbaru'), findsNothing);
  });
}
