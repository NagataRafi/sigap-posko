import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/wms_hazard_layer.dart';

/// Dapat di-override pada pengujian untuk tanggal deterministik.
final hazardLayerNowProvider = Provider<DateTime>((ref) => DateTime.now());

final magmaWmsLayersProvider = Provider<List<WmsHazardLayer>>((ref) {
  final now = ref.watch(hazardLayerNowProvider);
  return buildMagmaWmsHazardLayers(now);
});

class HazardLayerState {
  const HazardLayerState({
    this.selectedLayerName,
    this.opacity = 0.65,
    this.hiddenDueToError = false,
    this.errorMessage,
  });

  /// `null` = lapisan bahaya MATI (default).
  final String? selectedLayerName;

  /// Opasitas overlay WMS (`0.15` .. `1.0`).
  final double opacity;

  /// True jika tile WMS gagal dimuat sehingga layer disembunyikan sementara.
  final bool hiddenDueToError;

  /// Pesan gagal muat berbahasa Indonesia.
  final String? errorMessage;

  bool get isLayerRenderActive =>
      selectedLayerName != null && !hiddenDueToError;

  HazardLayerState copyWith({
    String? selectedLayerName,
    bool clearSelectedLayer = false,
    double? opacity,
    bool? hiddenDueToError,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HazardLayerState(
      selectedLayerName: clearSelectedLayer
          ? null
          : (selectedLayerName ?? this.selectedLayerName),
      opacity: opacity ?? this.opacity,
      hiddenDueToError: hiddenDueToError ?? this.hiddenDueToError,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HazardLayerController extends Notifier<HazardLayerState> {
  @override
  HazardLayerState build() => const HazardLayerState();

  void selectLayer(String? layerName) {
    if (layerName == null || layerName.isEmpty) {
      state = state.copyWith(
        clearSelectedLayer: true,
        hiddenDueToError: false,
        clearError: true,
      );
      return;
    }
    state = state.copyWith(
      selectedLayerName: layerName,
      hiddenDueToError: false,
      clearError: true,
    );
  }

  void setOpacity(double value) {
    state = state.copyWith(
      opacity: value.clamp(0.15, 1.0),
    );
  }

  void reportTileLoadFailure(WmsHazardLayer layer) {
    if (state.selectedLayerName != layer.layerName || state.hiddenDueToError) {
      return;
    }
    final detail = kIsWeb
        ? 'Lapisan bahaya "${layer.layerName}" gagal dimuat di browser (kemungkinan pembatasan CORS/403). '
            'Web memerlukan proksi server (atur WMS_BASE_URL).'
        : layer.isMonthlyForecast
            ? 'Lapisan prakiraan "${layer.layerName}" belum tersedia atau gagal dimuat, sehingga disembunyikan.'
            : 'Lapisan bahaya "${layer.layerName}" gagal dimuat dari server WMS, sehingga disembunyikan.';

    state = state.copyWith(
      hiddenDueToError: true,
      errorMessage: detail,
    );
  }

  void dismissError() {
    state = state.copyWith(
      clearSelectedLayer: true,
      hiddenDueToError: false,
      clearError: true,
    );
  }
}

final hazardLayerControllerProvider =
    NotifierProvider<HazardLayerController, HazardLayerState>(
  HazardLayerController.new,
);
