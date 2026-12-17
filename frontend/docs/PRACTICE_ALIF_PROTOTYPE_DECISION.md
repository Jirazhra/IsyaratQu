# Keputusan Prototipe Pemeriksaan Alif

Tanggal: 17 Desember 2026

Pengguna meminta dimulainya uji teknis pemeriksaan gerakan pada halaman Latihan, dimulai dari huruf Alif. Ini merupakan tambahan terbatas terhadap ruang lingkup versi pameran yang tercantum dalam BRD IsyaratQu v0.1.

Keputusan implementasi batch ini:
- Hanya membuat prototipe frontend untuk materi Alif statis.
- Menggunakan kategori umum `Thumb_Up` dari MediaPipe Gesture Recognizer sebagai pemeriksaan awal terhadap bentuk pada gambar referensi Alif.
- Memproses frame di perangkat dan tidak menyimpan atau mengirim foto/video mentah.
- Tidak mengubah API, database, `assessment_status`, atau halaman Progres.
- Tidak mengklaim akurasi pengenalan Kitabah. Hasil belum menjadi penilaian belajar resmi.
- Pekerjaan huruf lain, harakat, penyimpanan hasil, dan integrasi Progres ditunda sampai prototipe ini diuji dan batasan/metode penilaian disetujui.

Keputusan ini tidak menggantikan persyaratan BRD untuk dataset, pengujian antarperaga, dan evaluasi sebelum penilaian otomatis dijadikan fitur resmi.
