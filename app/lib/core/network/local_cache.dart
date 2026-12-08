import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cache luring sederhana berbasis `shared_preferences` untuk menyimpan
/// payload JSON terakhir beserta waktu simpan.
class LocalCache {
  const LocalCache();

  static const String _tsSuffix = '__saved_at';

  Future<void> writeString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
    await prefs.setString(
      '$key$_tsSuffix',
      DateTime.now().toUtc().toIso8601String(),
    );
  }

  Future<String?> readString(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  Future<DateTime?> readSavedAt(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$key$_tsSuffix');
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
    await prefs.remove('$key$_tsSuffix');
  }
}

final localCacheProvider = Provider<LocalCache>((ref) {
  return const LocalCache();
});
