import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';
import 'package:sigap_posko/core/config/app_config.dart';
import 'package:sigap_posko/core/routing/app_router.dart';
import 'package:sigap_posko/core/routing/app_routes.dart';
import 'package:sigap_posko/core/theme/app_theme.dart';
import 'package:sigap_posko/features/map/data/hazard_layer_provider.dart';
import 'package:sigap_posko/features/map/domain/wms_hazard_layer.dart';
import 'package:sigap_posko/features/map/presentation/hazard_layer_panel.dart';
import 'package:sigap_posko/features/map/presentation/map_screen.dart';
import 'package:sigap_posko/features/map/presentation/osm_map_widget.dart';
import 'package:sigap_posko/features/points/data/mock_points_repository.dart';
import 'package:sigap_posko/features/points/data/points_providers.dart';
import 'package:sigap_posko/features/points/domain/assembly_point.dart';
import 'package:sigap_posko/features/points/presentation/point_detail_screen.dart';

// 1x1 PNG transparan valid untuk stub TileProvider tanpa panggilan jaringan asli.
final Uint8List _kTransparentPng = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _StubSuccessTileProvider extends TileProvider {
  final List<String> requestedUrls = <String>[];

  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) {
    requestedUrls.add(getTileUrl(coordinates, options));
    return MemoryImage(_kTransparentPng);
  }
}

class _StubFailingImageProvider extends ImageProvider<_StubFailingImageProvider> {
  const _StubFailingImageProvider(this.url);

  final String url;

  @override
  Future<_StubFailingImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<_StubFailingImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _StubFailingImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(
      Future<ImageInfo>.error(Exception('Stub WMS 404/403 untuk $url')),
    );
  }
}

class _StubFailingTileProvider extends TileProvider {
  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) {
    return _StubFailingImageProvider(getTileUrl(coordinates, options));
  }
}

class _RemoteRouteFailingPointsRepository extends MockPointsRepository {
  _RemoteRouteFailingPointsRepository({this.statusCode = 429});

  final int statusCode;

  @override
  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  }) async {
    throw DioException(
      requestOptions: RequestOptions(path: '/route'),
      response: Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/route'),
        statusCode: statusCode,
        data: const <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'RATE_LIMITED',
            'message': 'rate limited',
          },
        },
      ),
      type: DioExceptionType.badResponse,
    );
  }
}

class _RemoteRouteSuccessPointsRepository extends MockPointsRepository {
  @override
  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  }) async {
    return EvacuationRoute(
      toPointId: toPointId,
      mode: mode,
      distanceMeters: 2100,
      durationSeconds: 1320,
      attribution: ComplianceConstants.osmAttribution,
      cached: false,
      provider: 'ors',
      isSample: false,
      isStraightLineFallback: false,
      geometryPoints: const <LatLng>[],
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Fase 4 unit tests (WMS layer catalog, dynamic month, AppConfig)', () {
    test('buildMagmaWmsHazardLayers formats prakiraan month without leading zero',
        () {
      final april = buildMagmaWmsHazardLayers(DateTime(2026, 4, 11));
      expect(
        april.map((e) => e.layerName),
        containsAllInOrder(<String>[
          'pmbgi:KRB_GA_2023_KSP',
          'pmbgi:ga_rek',
          'pmbgi:zkgt_indonesia',
          'pmbgi:krb_gempa_bumi_indonesia',
          'pmbgi:krb_tsunami_indonesia',
          'pmbgi:peta_potensi_tsunami_indonesia',
          'pmbgi:prakiraan_2026_4',
        ]),
      );

      final dec = buildMagmaWmsHazardLayers(DateTime(2026, 12, 11));
      expect(dec.last.layerName, equals('pmbgi:prakiraan_2026_12'));
      expect(dec.last.isMonthlyForecast, isTrue);

      final legendUrl = dec.first.buildLegendUrl(
        const AppConfig(
          useMock: true,
          apiBaseUrl: 'http://localhost:8000/api/v1',
          wmsBaseUrl: 'https://proxy.example.org/wms',
        ).wmsQueryBaseUrl,
      );
      expect(
        legendUrl,
        equals(
          'https://proxy.example.org/wms?service=WMS&request=GetLegendGraphic'
          '&format=image/png&version=1.1.1&layer=pmbgi%3AKRB_GA_2023_KSP',
        ),
      );
    });

    test('EvacuationRoute.straightLineFallback computes haversine straight line',
        () {
      final fallback = EvacuationRoute.straightLineFallback(
        toPointId: 'pt-1',
        fromLat: -7.6800,
        fromLng: 110.4150,
        toLat: -7.6650,
        toLng: 110.4200,
        mode: 'foot',
        reason: 'Timeout',
      );
      expect(fallback.isStraightLineFallback, isTrue);
      expect(fallback.distanceMeters, greaterThan(1500));
      expect(fallback.distanceMeters, lessThan(2200));
      expect(fallback.geometryPoints.length, equals(2));
      expect(fallback.attribution, equals(ComplianceConstants.osmAttribution));
    });
  });

  group('Fase 4 widget tests (Rute mock/fallback & Lapisan Bahaya WMS)', () {
    testWidgets(
      'Bottom sheet Rute button opens detail route screen with Data contoh in mock mode',
      (tester) async {
        final stubOsmProvider = _StubSuccessTileProvider();
        final router = createAppRouter(initialLocation: AppRoutes.map);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              osmTileProviderProvider.overrideWithValue(stubOsmProvider),
              wmsTileProviderProvider.overrideWithValue(_StubSuccessTileProvider()),
              pointsRepositoryProvider.overrideWithValue(MockPointsRepository()),
            ],
            child: MaterialApp.router(
              theme: AppTheme.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Ketuk marker pertama di peta untuk memunculkan bottom sheet
        await tester.tap(find.byType(PointMapMarker).first, warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(find.text('Rute'), findsWidgets);
        await tester.tap(find.text('Rute').last);
        await tester.pumpAndSettle();

        // Kini berada di PointDetailScreen (layar 03) dengan label Data contoh
        expect(find.text('Detail Titik Kumpul'), findsOneWidget);
        expect(find.text('Rute Evakuasi'), findsOneWidget);
        expect(find.text('Data contoh'), findsOneWidget);
        expect(
          find.textContaining(ComplianceConstants.osmAttribution),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'Remote /route failure (429) falls back to haversine straight line with clear label',
      (tester) async {
        final stubOsm = _StubSuccessTileProvider();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              osmTileProviderProvider.overrideWithValue(stubOsm),
              wmsTileProviderProvider.overrideWithValue(_StubSuccessTileProvider()),
              pointsRepositoryProvider.overrideWithValue(
                _RemoteRouteFailingPointsRepository(statusCode: 429),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const PointDetailScreen(
                pointId: '22222222-2222-4222-8222-222222222201',
                focusRoute: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Jarak garis lurus, rute tidak tersedia'),
          findsOneWidget,
        );
        expect(find.textContaining('Perkiraan ~'), findsOneWidget);
        expect(find.text('Coba Muat Ulang Rute'), findsOneWidget);
      },
    );

    testWidgets(
      'Remote /route success displays OSM attribution and routing service name',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              osmTileProviderProvider.overrideWithValue(_StubSuccessTileProvider()),
              wmsTileProviderProvider.overrideWithValue(_StubSuccessTileProvider()),
              pointsRepositoryProvider
                  .overrideWithValue(_RemoteRouteSuccessPointsRepository()),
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

        expect(
          find.textContaining('OpenRouteService (via server)'),
          findsOneWidget,
        );
        expect(
          find.textContaining(ComplianceConstants.osmAttribution),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'Hazard layer panel defaults to OFF, selects layer, shows legend & opacity, and turns OFF',
      (tester) async {
        final stubOsm = _StubSuccessTileProvider();
        final stubWms = _StubSuccessTileProvider();
        final legendUrlsSeen = <String>[];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              osmTileProviderProvider.overrideWithValue(stubOsm),
              wmsTileProviderProvider.overrideWithValue(stubWms),
              hazardLayerNowProvider.overrideWithValue(DateTime(2026, 12, 11)),
              wmsLegendWidgetBuilderProvider.overrideWithValue(
                (context, layer, legendUrl) {
                  legendUrlsSeen.add(legendUrl);
                  return Text('STUB_LEGEND:$legendUrl');
                },
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const MapScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Default MATI -> tidak ada permintaan WMS tile sama sekali
        expect(stubWms.requestedUrls, isEmpty);
        expect(find.text('Lapisan Bahaya'), findsOneWidget);

        // Buka panel Lapisan Bahaya
        await tester.tap(find.text('Lapisan Bahaya'));
        await tester.pumpAndSettle();

        expect(find.text('Lapisan Bahaya (WMS)'), findsOneWidget);
        expect(find.text('Mati (Nonaktif)'), findsOneWidget);
        expect(find.text('pmbgi:KRB_GA_2023_KSP'), findsOneWidget);
        expect(find.text('pmbgi:prakiraan_2026_12'), findsOneWidget);
        expect(
          find.textContaining(ComplianceConstants.magmaAttribution),
          findsWidgets,
        );
        expect(
          find.textContaining(ComplianceConstants.disclaimerShort),
          findsWidgets,
        );

        // Pilih KRB Gunungapi
        await tester.tap(find.text('KRB Gunungapi'));
        await tester.pumpAndSettle();

        expect(legendUrlsSeen, isNotEmpty);
        expect(legendUrlsSeen.last, contains('request=GetLegendGraphic'));
        expect(legendUrlsSeen.last, contains('format=image/png'));
        expect(legendUrlsSeen.last, contains('pmbgi%3AKRB_GA_2023_KSP'));

        // Stub TileProvider dipanggil dengan WMS 1.1.1 GetMap tanpa jaringan asli
        expect(stubWms.requestedUrls, isNotEmpty);
        expect(stubWms.requestedUrls.first, contains('service=WMS'));
        expect(stubWms.requestedUrls.first, contains('version=1.1.1'));
        expect(
          stubWms.requestedUrls.first,
          contains('layers=pmbgi%3AKRB_GA_2023_KSP'),
        );

        // Matikan kembali lapisan bahaya
        await tester.tap(find.text('Mati (Nonaktif)'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Legenda: pmbgi:'), findsNothing);
      },
    );

    testWidgets(
      'Failing WMS layer hides itself and displays clear Indonesian error message',
      (tester) async {
        final stubFailingWms = _StubFailingTileProvider();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              enableOsmNetworkTilesProvider.overrideWithValue(false),
              osmTileProviderProvider.overrideWithValue(_StubSuccessTileProvider()),
              wmsTileProviderProvider.overrideWithValue(stubFailingWms),
              hazardLayerNowProvider.overrideWithValue(DateTime(2026, 12, 11)),
              wmsLegendWidgetBuilderProvider.overrideWithValue(
                (context, layer, legendUrl) => const SizedBox.shrink(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const MapScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Lapisan Bahaya'));
        await tester.pumpAndSettle();

        // Gulir ke item prakiraan bulanan dan pilih
        await tester.scrollUntilVisible(
          find.text('pmbgi:prakiraan_2026_12'),
          200,
          scrollable: find.descendant(
            of: find.byType(HazardLayerPanel),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.ensureVisible(find.text('pmbgi:prakiraan_2026_12'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('pmbgi:prakiraan_2026_12'));
        await tester.pumpAndSettle();
        // Biarkan callback microtask errorTileCallback memproses error
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.textContaining('disembunyikan'),
          findsWidgets,
        );
      },
    );
  });
}
