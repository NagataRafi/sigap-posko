import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/theme/design_tokens.dart';

/// Layar 10 — State: Loading (kerangka).
class LoadingStateScreen extends StatelessWidget {
  const LoadingStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Memuat Data')),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Column(
          children: [
            DisclaimerBanner(compact: true),
            Expanded(child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }
}

/// Layar 11 — State: Kosong (kerangka).
class EmptyStateScreen extends StatelessWidget {
  const EmptyStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Data Kosong')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.s4),
          child: Text('Kerangka Layar 11 — State Kosong'),
        ),
      ),
    );
  }
}

/// Layar 12 — State: Error (kerangka).
class ErrorStateScreen extends StatelessWidget {
  const ErrorStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gagal Memuat')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.s4),
          child: Text('Kerangka Layar 12 — State Error'),
        ),
      ),
    );
  }
}

/// Layar 13 — State: Offline / Cache Kedaluwarsa (kerangka).
class OfflineExpiredStateScreen extends StatelessWidget {
  const OfflineExpiredStateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mode Offline / Cache Kedaluwarsa')),
      body: const Padding(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DisclaimerBanner(compact: true),
            SizedBox(height: AppSpacing.s3),
            FreshnessBadge(freshness: DataFreshness.stale),
            SizedBox(height: AppSpacing.s3),
            Text('Kerangka Layar 13 — State Offline & Cache Kedaluwarsa'),
          ],
        ),
      ),
    );
  }
}
