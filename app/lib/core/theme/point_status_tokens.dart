import 'package:material_ui/material_ui.dart';

/// Status publik titik kumpul sesuai kontrak API dan spesifikasi desain.
///
/// Tidak pernah menggunakan kata "resmi" atau "disetujui pemerintah" untuk
/// status relawan.
enum AssemblyPointStatus {
  /// Usulan warga yang masih menunggu verifikasi relawan.
  community,

  /// Sudah diverifikasi lapangan oleh relawan lokal (bukan status resmi pemerintah).
  verified,
}

enum PointBorderPattern { solid, dashed }

/// Token visual satu status titik kumpul (membedakan non-warna: ikon + pola border + warna + label).
@immutable
class PointStatusStyle {
  const PointStatusStyle({
    required this.status,
    required this.label,
    required this.fullLabel,
    required this.icon,
    required this.borderPattern,
    required this.color,
    required this.background,
    required this.onBackground,
  });

  final AssemblyPointStatus status;
  final String label;
  final String fullLabel;
  final IconData icon;
  final PointBorderPattern borderPattern;
  final Color color;
  final Color background;
  final Color onBackground;
}

/// `ThemeExtension` untuk token status titik kumpul dari `docs/design/tokens.json`.
@immutable
class PointStatusTokens extends ThemeExtension<PointStatusTokens> {
  const PointStatusTokens({
    required this.community,
    required this.verified,
  });

  static const light = PointStatusTokens(
    community: PointStatusStyle(
      status: AssemblyPointStatus.community,
      label: 'Usulan Komunitas',
      fullLabel: 'Usulan Komunitas (Menunggu Verifikasi)',
      icon: Icons.schedule,
      borderPattern: PointBorderPattern.dashed,
      color: Color(0xFF6B3FA0),
      background: Color(0xFFEFE6FA),
      onBackground: Color(0xFF381C5C),
    ),
    verified: PointStatusStyle(
      status: AssemblyPointStatus.verified,
      label: 'Terverifikasi Relawan',
      fullLabel: 'Terverifikasi Relawan',
      icon: Icons.verified_user_outlined,
      borderPattern: PointBorderPattern.solid,
      color: Color(0xFF146C43),
      background: Color(0xFFD8F3E5),
      onBackground: Color(0xFF0B3D26),
    ),
  );

  final PointStatusStyle community;
  final PointStatusStyle verified;

  PointStatusStyle forStatus(AssemblyPointStatus status) {
    return switch (status) {
      AssemblyPointStatus.community => community,
      AssemblyPointStatus.verified => verified,
    };
  }

  @override
  PointStatusTokens copyWith({
    PointStatusStyle? community,
    PointStatusStyle? verified,
  }) {
    return PointStatusTokens(
      community: community ?? this.community,
      verified: verified ?? this.verified,
    );
  }

  @override
  PointStatusTokens lerp(ThemeExtension<PointStatusTokens>? other, double t) {
    if (other is! PointStatusTokens) return this;
    return t < 0.5 ? this : other;
  }
}

/// Chip status titik kumpul yang membedakan `community` dan `verified`
/// secara non-warna (ikon + pola garis solid/dashed + label teks).
class PointStatusChip extends StatelessWidget {
  const PointStatusChip({
    required this.status,
    this.showFullLabel = false,
    super.key,
  });

  final AssemblyPointStatus status;
  final bool showFullLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<PointStatusTokens>() ??
        PointStatusTokens.light;
    final style = tokens.forStatus(status);
    final label = showFullLabel ? style.fullLabel : style.label;

    final chipBody = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(999),
        border: style.borderPattern == PointBorderPattern.solid
            ? Border.all(color: style.color, width: 1.2)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 16, color: style.onBackground),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: style.onBackground,
                  ),
            ),
          ),
        ],
      ),
    );

    if (style.borderPattern == PointBorderPattern.dashed) {
      return CustomPaint(
        foregroundPainter: _DashedPillBorderPainter(color: style.color),
        child: chipBody,
      );
    }
    return chipBody;
  }
}

class _DashedPillBorderPainter extends CustomPainter {
  const _DashedPillBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final path = Path()..addRRect(rrect);
    const dashLength = 5.0;
    const gapLength = 3.5;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPillBorderPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
