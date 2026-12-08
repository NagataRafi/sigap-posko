import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sigap_posko/app.dart';
import 'package:sigap_posko/core/compliance/compliance_constants.dart';

void main() {
  testWidgets('Beranda mock renders compliance widgets, sample MAGMA, and 4 nav tabs',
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

    // Data mock MAGMA beserta atribusi & kesegaran
    expect(find.text('Gunung Merapi'), findsOneWidget);
    expect(
      find.textContaining(ComplianceConstants.magmaAttribution),
      findsWidgets,
    );
    expect(find.text('Terbaru'), findsOneWidget);

    // Token status titik kumpul (gulir agar terlihat pada layar 390x844)
    await tester.scrollUntilVisible(
      find.text('Terverifikasi Relawan'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Terverifikasi Relawan'), findsOneWidget);
    expect(
      find.textContaining('Usulan Komunitas'),
      findsOneWidget,
    );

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

    // Verifikasi perpindahan tab Bottom Navigation & routing go_router dengan material_ui
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Peta'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Peta Evakuasi'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Checklist'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Checklist Kesiapsiagaan'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Posko'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Buka Layar Validator (07)'), findsOneWidget);

    await tester.tap(find.text('Buka Layar Validator (07)'));
    await tester.pumpAndSettle();
    expect(find.text('Validator Relawan'), findsOneWidget);
  });
}
