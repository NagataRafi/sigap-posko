import 'dart:typed_data';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../auth/data/auth_providers.dart';
import '../../map/data/location_service.dart';
import '../../map/presentation/osm_map_widget.dart';
import '../data/points_providers.dart';

const int kMaxPointPhotoBytes = 5 * 1024 * 1024;
const List<String> kAllowedPhotoExtensions = ['jpg', 'jpeg', 'png'];

class PickedPhotoData {
  const PickedPhotoData({
    required this.bytes,
    required this.filename,
  });

  final Uint8List bytes;
  final String filename;
}

/// Wrapper agar `image_picker` dapat di-mock pada widget test.
class PointPhotoPicker {
  final ImagePicker _picker = ImagePicker();

  Future<PickedPhotoData?> pickImage(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1920,
      imageQuality: 85,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedPhotoData(bytes: bytes, filename: file.name);
  }
}

final pointPhotoPickerProvider = Provider<PointPhotoPicker>((ref) {
  return PointPhotoPicker();
});

/// Validasi sisi klien sebagai kemudahan pengguna (validasi utama di server).
String? validatePointPhotoClient(PickedPhotoData photo) {
  final dotIdx = photo.filename.lastIndexOf('.');
  final ext = dotIdx >= 0 ? photo.filename.substring(dotIdx + 1).toLowerCase() : '';
  if (!kAllowedPhotoExtensions.contains(ext)) {
    return 'Format foto harus JPG, JPEG, atau PNG (validasi lanjutan di server).';
  }
  if (photo.bytes.length > kMaxPointPhotoBytes) {
    return 'Ukuran foto melebihi 5 MB. Pilih foto yang lebih kecil.';
  }
  return null;
}

/// Form Tambah Titik Kumpul 5 Langkah (`04a`–`04e`).
class AddPointScreen extends ConsumerStatefulWidget {
  const AddPointScreen({super.key});

  @override
  ConsumerState<AddPointScreen> createState() => _AddPointScreenState();
}

class _AddPointScreenState extends ConsumerState<AddPointScreen> {
  static const _categories = [
    'Lapangan Terbuka',
    'Sekolah',
    'Balai Desa',
    'Masjid/Tempat Ibadah',
    'Posko Sementara',
    'Lainnya',
  ];

  int _step = 0;
  LatLng _pinnedLocation = kDefaultMapCenter;
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _capacityController = TextEditingController(text: '100');
  final _descriptionController = TextEditingController();
  final _regionNameController = TextEditingController(text: 'Sleman');
  final _regionCodeController = TextEditingController(text: '3404');

  String _selectedCategory = _categories.first;
  bool _hasWater = true;
  bool _hasSanitation = true;
  bool _isDisabilityAccessible = false;

  PickedPhotoData? _selectedPhoto;
  String? _photoError;
  String? _formError;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _capacityController.dispose();
    _descriptionController.dispose();
    _regionNameController.dispose();
    _regionCodeController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    await ref.read(userLocationProvider.notifier).requestLocation();
    final pos = ref.read(userLocationProvider).position;
    if (pos != null && mounted) {
      setState(() => _pinnedLocation = pos);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    setState(() => _photoError = null);
    try {
      final picked = await ref.read(pointPhotoPickerProvider).pickImage(source);
      if (picked == null) return;
      final validationError = validatePointPhotoClient(picked);
      if (validationError != null) {
        setState(() {
          _selectedPhoto = null;
          _photoError = validationError;
        });
        return;
      }
      setState(() {
        _selectedPhoto = picked;
        _photoError = null;
      });
    } catch (_) {
      setState(() => _photoError = 'Gagal memilih foto dari perangkat.');
    }
  }

  bool _validateCurrentStep() {
    setState(() => _formError = null);
    if (_step == 1) {
      if (_nameController.text.trim().length < 3) {
        setState(() => _formError = 'Nama titik kumpul minimal 3 karakter.');
        return false;
      }
      final cap = int.tryParse(_capacityController.text.trim());
      if (cap == null || cap <= 0) {
        setState(() => _formError = 'Kapasitas harus berupa angka lebih dari 0.');
        return false;
      }
    }
    return true;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _formError = null;
    });

    try {
      final repo = ref.read(pointsRepositoryProvider);
      final capacity = int.tryParse(_capacityController.text.trim()) ?? 100;
      final created = await repo.createPoint(
        name: _nameController.text.trim(),
        category: _selectedCategory,
        capacity: capacity,
        hasWater: _hasWater,
        hasSanitation: _hasSanitation,
        isDisabilityAccessible: _isDisabilityAccessible,
        lat: _pinnedLocation.latitude,
        lng: _pinnedLocation.longitude,
        address: _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        regionCode: _regionCodeController.text.trim().isEmpty
            ? null
            : _regionCodeController.text.trim(),
        regionName: _regionNameController.text.trim().isEmpty
            ? null
            : _regionNameController.text.trim(),
      );

      if (_selectedPhoto != null) {
        await repo.uploadPointPhoto(
          created.id,
          bytes: _selectedPhoto!.bytes,
          filename: _selectedPhoto!.filename,
        );
      }

      ref.invalidate(assemblyPointsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Usulan titik berhasil dikirim dengan status Usulan Komunitas.',
            ),
          ),
        );
        context.go(AppRoutes.map);
      }
    } catch (err) {
      final apiErr = ApiException.fromError(err);
      if (mounted) {
        setState(() {
          _submitting = false;
          _formError = apiErr.userFriendlyMessage;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authSessionProvider);
    if (!auth.canSubmitCommunityData) {
      return Scaffold(
        appBar: AppBar(title: const Text('Usulkan Titik Kumpul')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 52),
                  const SizedBox(height: AppSpacing.s3),
                  Text(
                    'Login Diperlukan',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  const Text(
                    'Untuk mengusulkan titik kumpul baru, silakan masuk terlebih dahulu.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  FilledButton(
                    onPressed: () => context.go(AppRoutes.auth),
                    child: const Text('Masuk Sekarang'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    const stepTitles = [
      '1. Lokasi',
      '2. Kategori & Kapasitas',
      '3. Fasilitas',
      '4. Foto Lokasi',
      '5. Ringkasan & Kirim',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Usulkan Titik Kumpul'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s4,
                  AppSpacing.s3,
                  AppSpacing.s4,
                  AppSpacing.s2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Langkah ${_step + 1} dari 5: ${stepTitles[_step]}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.s2),
                    LinearProgressIndicator(value: (_step + 1) / 5),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.s4),
                  child: _buildStepBody(context),
                ),
              ),
              if (_formError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s4,
                    vertical: AppSpacing.s1,
                  ),
                  child: Text(
                    _formError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: Row(
                  children: [
                    if (_step > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _submitting
                              ? null
                              : () => setState(() {
                                    _formError = null;
                                    _step -= 1;
                                  }),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(
                              AppSpacing.minTouchTarget,
                            ),
                          ),
                          child: const Text('Sebelumnya'),
                        ),
                      ),
                    if (_step > 0) const SizedBox(width: AppSpacing.s3),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submitting
                            ? null
                            : () {
                                if (_step < 4) {
                                  if (_validateCurrentStep()) {
                                    setState(() => _step += 1);
                                  }
                                } else {
                                  _submit();
                                }
                              },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppSpacing.minTouchTarget,
                          ),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(_step < 4 ? 'Lanjut' : 'Kirim Usulan'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(BuildContext context) {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Ketuk peta untuk menempatkan pin lokasi titik kumpul atau gunakan lokasi perangkat Anda.',
            ),
            const SizedBox(height: AppSpacing.s2),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _useCurrentLocation,
                icon: const Icon(Icons.my_location),
                label: const Text('Gunakan Lokasi Saya'),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            SizedBox(
              height: 240,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: OsmMapCanvas(
                  initialCenter: _pinnedLocation,
                  initialZoom: 13.5,
                  onTap: (_, latLng) => setState(() => _pinnedLocation = latLng),
                  markers: [
                    Marker(
                      point: _pinnedLocation,
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.location_on,
                        size: 40,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s2),
            Text(
              'Koordinat: ${_pinnedLocation.latitude.toStringAsFixed(5)}, '
              '${_pinnedLocation.longitude.toStringAsFixed(5)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Alamat atau patokan lokasi (opsional)',
                hintText: 'Contoh: Sebelah timur Balai Desa Umbulharjo',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nama Titik Kumpul *',
                hintText: 'Contoh: Lapangan Balai Desa Umbulharjo',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Kategori Tempat',
                border: OutlineInputBorder(),
              ),
              items: _categories
                  .map(
                    (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                  )
                  .toList(growable: false),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _capacityController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Perkiraan Kapasitas (orang) *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _regionNameController,
              decoration: const InputDecoration(
                labelText: 'Kabupaten / Kota',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        );

      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              title: const Text('Air Bersih Tersedia'),
              subtitle: const Text('Ada sumber air bersih untuk pengungsi'),
              value: _hasWater,
              onChanged: (val) => setState(() => _hasWater = val),
            ),
            SwitchListTile(
              title: const Text('MCK / Sanitasi Tersedia'),
              subtitle: const Text('Tersedia toilet yang dapat digunakan'),
              value: _hasSanitation,
              onChanged: (val) => setState(() => _hasSanitation = val),
            ),
            SwitchListTile(
              title: const Text('Akses Ramah Disabilitas'),
              subtitle: const Text('Jalur landai atau akses kursi roda'),
              value: _isDisabilityAccessible,
              onChanged: (val) => setState(() => _isDisabilityAccessible = val),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan kondisi lapangan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        );

      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Unggah foto lokasi (opsional, format JPG/JPEG/PNG maksimal 5 MB). '
              'Validasi ukuran dan jenis berkas di perangkat ini bersifat kemudahan; '
              'validasi utama tetap dilakukan di server.',
            ),
            const SizedBox(height: AppSpacing.s3),
            Wrap(
              spacing: AppSpacing.s3,
              runSpacing: AppSpacing.s2,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Pilih dari Galeri'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Ambil Foto'),
                ),
              ],
            ),
            if (_photoError != null) ...[
              const SizedBox(height: AppSpacing.s3),
              Text(
                _photoError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_selectedPhoto != null) ...[
              const SizedBox(height: AppSpacing.s3),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(_selectedPhoto!.filename),
                  subtitle: Text(
                    '${(_selectedPhoto!.bytes.length / 1024).toStringAsFixed(1)} KB',
                  ),
                  trailing: IconButton(
                    tooltip: 'Hapus foto',
                    onPressed: () => setState(() => _selectedPhoto = null),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              ),
            ],
          ],
        );

      case 4:
      default:
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PointStatusChip(
                  status: AssemblyPointStatus.community,
                  showFullLabel: true,
                ),
                const SizedBox(height: AppSpacing.s2),
                Text(
                  _nameController.text.trim(),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.s2),
                Text('Kategori: $_selectedCategory'),
                Text('Kapasitas: ${_capacityController.text.trim()} orang'),
                Text(
                  'Koordinat: ${_pinnedLocation.latitude.toStringAsFixed(5)}, '
                  '${_pinnedLocation.longitude.toStringAsFixed(5)}',
                ),
                Text('Air Bersih: ${_hasWater ? "Ya" : "Tidak"}'),
                Text('MCK: ${_hasSanitation ? "Ya" : "Tidak"}'),
                Text(
                  'Akses Disabilitas: ${_isDisabilityAccessible ? "Ya" : "Tidak"}',
                ),
                Text(
                  'Foto: ${_selectedPhoto?.filename ?? "Tidak ada"}',
                ),
              ],
            ),
          ),
        );
    }
  }
}
