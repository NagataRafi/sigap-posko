import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationPermissionStatus {
  idle,
  loading,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  error,
}

class LocationState {
  const LocationState({
    this.status = LocationPermissionStatus.idle,
    this.position,
    this.message,
  });

  final LocationPermissionStatus status;
  final LatLng? position;
  final String? message;

  bool get isLoading => status == LocationPermissionStatus.loading;
  bool get hasPosition => position != null;
  bool get needsSettings =>
      status == LocationPermissionStatus.deniedForever ||
      status == LocationPermissionStatus.serviceDisabled;
}

class LocationService {
  Future<LocationState> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationState(
          status: LocationPermissionStatus.serviceDisabled,
          message:
              'Layanan lokasi (GPS) nonaktif. Aktifkan GPS untuk melihat jarak dari posisi Anda.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const LocationState(
          status: LocationPermissionStatus.denied,
          message:
              'Izin lokasi ditolak. Peta tetap menampilkan titik kumpul di area Merapi.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationState(
          status: LocationPermissionStatus.deniedForever,
          message:
              'Izin lokasi ditolak permanen. Buka pengaturan aplikasi untuk mengizinkan akses lokasi.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LocationState(
        status: LocationPermissionStatus.granted,
        position: LatLng(pos.latitude, pos.longitude),
      );
    } catch (_) {
      return const LocationState(
        status: LocationPermissionStatus.error,
        message: 'Gagal mendapatkan lokasi saat ini. Coba lagi.',
      );
    }
  }

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  Future<bool> openAppSettings() => Geolocator.openAppSettings();
}

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

class UserLocationController extends Notifier<LocationState> {
  @override
  LocationState build() => const LocationState();

  Future<void> requestLocation() async {
    state = LocationState(
      status: LocationPermissionStatus.loading,
      position: state.position,
    );
    final result = await ref.read(locationServiceProvider).getCurrentLocation();
    state = result;
  }

  Future<void> openSettings() async {
    final service = ref.read(locationServiceProvider);
    if (state.status == LocationPermissionStatus.serviceDisabled) {
      await service.openLocationSettings();
    } else {
      await service.openAppSettings();
    }
  }
}

final userLocationProvider =
    NotifierProvider<UserLocationController, LocationState>(
  UserLocationController.new,
);
