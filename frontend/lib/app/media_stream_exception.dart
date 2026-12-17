class MediaStreamException implements Exception {
  const MediaStreamException(this.statusCode);

  final int? statusCode;

  String get userMessage => switch (statusCode) {
    401 => 'Sesi berakhir. Masuk kembali untuk memutar video.',
    403 => 'Akses ke video ini tidak diizinkan.',
    404 => 'Video untuk materi ini tidak tersedia.',
    _ => 'Video gagal dimuat. Periksa koneksi lalu coba lagi.',
  };
}
