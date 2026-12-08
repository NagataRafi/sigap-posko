import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/compliance/compliance_constants.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';

class SigapPoskoApp extends ConsumerWidget {
  const SigapPoskoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: ComplianceConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
    );
  }
}
