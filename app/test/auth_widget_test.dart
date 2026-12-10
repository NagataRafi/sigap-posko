import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigap_posko/core/network/token_storage.dart';
import 'package:sigap_posko/features/auth/presentation/auth_screen.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> clearAccessToken() async => _token = null;

  @override
  Future<String?> readAccessToken() async => _token;

  @override
  Future<void> writeAccessToken(String token) async => _token = token;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
      'AuthScreen supports register without role, guest mode, and validator scopes',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(_InMemoryTokenStorage()),
        ],
        child: const MaterialApp(
          home: AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tab Daftar Akun tidak memiliki pilihan role (kontrak v2: selalu warga)
    await tester.tap(find.text('Daftar Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Lengkap'), findsOneWidget);
    expect(find.text('Daftar sebagai Warga'), findsOneWidget);
    expect(find.text('Lanjut Tanpa Masuk (Mode Warga)'), findsOneWidget);

    // Kembali ke tab Masuk dan login sebagai validator mock
    await tester.tap(find.text('Masuk').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'validator@sigap-posko.org',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Kata Sandi'),
      'DemoPassword123!',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    // Profil menampilkan peran & cakupan wilayah validator
    expect(find.text('Relawan Validator Sleman (Demo)'), findsOneWidget);
    expect(find.text('Peran: Relawan Validator'), findsOneWidget);
    expect(
      find.textContaining('Kabupaten Sleman, DI Yogyakarta (34.04)'),
      findsOneWidget,
    );
  });
}
