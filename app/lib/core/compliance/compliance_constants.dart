/// Konstanta kepatuhan wajib SIGAP-Posko sesuai peraturan MAGMA API Hack 2026
/// dan spesifikasi desain (`docs/design/screens-and-components.md`).
abstract final class ComplianceConstants {
  static const String appName = 'SIGAP-Posko';

  /// Atribusi wajib sumber data geologi.
  static const String magmaAttribution = 'MAGMA Indonesia, PVMBG';

  /// Atribusi wajib peta & rute berbasis OpenStreetMap.
  static const String osmAttribution = '© OpenStreetMap contributors';

  /// Disclaimer ringkas yang tampil di banner permanen dan kartu MAGMA.
  static const String disclaimerShort = 'Bukan kanal peringatan resmi';

  /// Disclaimer lengkap untuk layar Tentang & Atribusi serta header informasi.
  static const String disclaimerFull =
      'Bukan kanal peringatan resmi. Rujuk selalu informasi resmi '
      'MAGMA Indonesia, PVMBG dan BPBD setempat.';

  /// Penegasan identitas visual dan kelembagaan independen.
  static const String independentIdentityNote =
      'SIGAP-Posko adalah aplikasi independen dan tidak berafiliasi dengan '
      'MAGMA Indonesia, PVMBG, BMKG, maupun BNPB.';

  /// Klarifikasi status verifikasi relawan vs status resmi pemerintah.
  static const String volunteerStatusNote =
      'Status "Terverifikasi Relawan" menandakan pengecekan lapangan oleh '
      'relawan lokal, bukan penetapan resmi pemerintah.';
}
