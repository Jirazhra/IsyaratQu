# AGENTS.md — Panduan Pengembangan IsyaratQu

## A. Project Overview

- **BRD_IsyaratQu_v0.1.txt adalah sumber utama kebutuhan bisnis dan fungsional.** Baca BRD sebelum mengubah fitur. Perlakukan isinya sebagai target, bukan bukti fitur sudah tersedia.
- Figma dan berkas pada `design/web` adalah referensi visual website yang disetujui. Backend yang berjalan serta dokumentasi kontrak API menjadi acuan integrasi; verifikasi implementasi aktual sebelum mengandalkannya.
- Jangan mengarang kebutuhan, mengubah metode pembelajaran, atau memperluas ruang lingkup secara diam-diam. Catat usulan dan keputusan terbuka untuk persetujuan.
- IsyaratQu adalah aplikasi pembelajaran Al-Qur'an isyarat yang mendampingi pengguna dan tidak menggantikan pengajar.

## B. Technology Stack

- Frontend: Flutter Web dan Dart.
- Backend: PHP 8.3 dengan PDO.
- Database: MySQL.
- Lingkungan pengembangan lokal: Laragon.
- Editor: VS Code dengan Codex.
- Jangan menyimpulkan konfigurasi atau status implementasi dari stack yang direncanakan. Pada snapshot yang diperiksa, `frontend/` berisi aset dan belum memiliki `pubspec.yaml`; `frontend.zip` juga berisi aset. Periksa keadaan terkini sebelum memilih langkah teknis. Jangan menginisialisasi Flutter kecuali termasuk ruang lingkup yang disetujui.

## C. Design Guidelines

- Pertahankan warna, tipografi, maskot Lumi dan Mimi, ilustrasi, ikon, serta struktur halaman yang telah disetujui.
- Jangan mendesain ulang layout Figma, mengubah struktur UI/UX, menghapus, atau mengganti elemen yang disepakati tanpa persetujuan eksplisit.
- Bila desain tampak memiliki kekurangan atau kebutuhan visual belum jelas, laporkan temuan dan dampaknya, lalu tunggu persetujuan sebelum mengubah desain.
- Implementasikan layout responsif dan aksesibel. Ikuti komposisi web desktop yang disetujui; jangan sekadar mengecilkan layout desktop untuk Android.
- Jaga konsistensi identitas visual di seluruh halaman. Penyempurnaan teknis tidak boleh mengubah desain yang disepakati tanpa persetujuan.

## D. Anti-AI Slop Guidelines

- Terapkan skill `antislop` sebagai filter sepanjang perencanaan dan implementasi.
- Jalankan audit `antislop-master` pada akhir setiap batch yang selesai. Tinjau indikator berdasarkan bukti, tujuan produk, dan tingkat keparahannya; teknik visual tidak otomatis salah bila punya alasan yang jelas.
- Gunakan `antislop-code` hanya untuk meninjau atau mengubah komentar kode. Jangan mengubah logika program melalui skill ini.
- Hindari layout generik buatan AI, dekorasi yang tidak perlu, pengulangan komponen tanpa alasan, klaim atau konten palsu, serta elemen UI yang tidak bermakna.
- Setiap elemen antarmuka harus punya tujuan yang jelas. Pertahankan elemen desain yang telah disetujui; jangan menggantinya atas dasar preferensi estetika sendiri.

## E. Coding Standards

- Terapkan clean code dan pisahkan tanggung jawab antarlapisan.
- Gunakan struktur proyek yang jelas dan mudah dipelihara serta penamaan yang konsisten.
- Buat fungsi dan widget terfokus. Hindari duplikasi yang tidak perlu dan abstraksi yang tidak memberi manfaat nyata.
- Tulis komentar fungsi secara ringkas hanya bila menjelaskan tanggung jawab penting, aturan bisnis, batasan, atau perilaku yang tidak jelas dari kode.
- Tangani kegagalan secara konsisten dan berikan umpan balik yang dapat dipahami pengguna.
- Jangan menambahkan dependency tanpa alasan teknis yang jelas dan persetujuan bila perubahan itu berdampak pada ruang lingkup atau lingkungan proyek.
- Ikuti praktik Flutter/Dart yang sesuai: widget terkomposisi, state dan lifecycle yang aman, layout adaptif, serta pengelolaan sumber daya seperti controller dan kamera yang benar.

## F. Security Standards

- Jangan hardcode kredensial. Jangan commit berkas `.env`, token, password, atau rahasia lainnya. Gunakan `.env.example` hanya untuk nilai contoh yang tidak rahasia.
- Validasi input di klien untuk pengalaman pengguna dan validasi ulang di server sebagai batas kepercayaan.
- Jangan mempercayai identitas, role, kepemilikan data, skor, waktu, atau nilai otorisasi yang dikirim frontend.
- Tegakkan autentikasi dan otorisasi di backend pada setiap endpoint yang memerlukannya. Ambil identitas dan role dari sesi/token yang telah diverifikasi.
- Lindungi data pengguna, batasi akses berdasarkan kepemilikan, gunakan PDO prepared statements, dan jangan mengembalikan password atau token.
- Jangan menyimpan rekaman kamera mentah secara default. Jangan menaruh file privat di direktori publik.

## G. BRD BUSINESS RULES

- Membuka materi tidak otomatis menandainya selesai. Penyelesaian adalah tindakan eksplisit dan bukan bukti penguasaan.
- Backend memeriksa jawaban dan menghitung skor kuis berdasarkan kunci pada versi percobaan. Jangan menerima skor dari frontend.
- Simpan setiap percobaan kuis sebagai riwayat tersendiri. Percobaan sebelumnya tidak dihapus atau dihitung ulang diam-diam setelah perubahan kuis.
- Progres belajar harus persisten di MySQL dan hanya dapat diakses oleh pemiliknya atau admin sesuai kewenangan.
- Latihan kamera tanpa model pengenalan yang benar-benar tersedia dan diuji hanya mencatat kegiatan praktik; jangan menghasilkan skor atau label ketepatan.
- Jangan mengirim atau menyimpan rekaman foto/video mentah latihan secara default.
- Materi dan kuis berstatus draft tidak boleh tersedia bagi learner. Materi hanya diterbitkan setelah persyaratan pemeriksaan dan sumber terpenuhi.
- Maskot bersifat dekoratif atau bantuan dan tidak boleh disajikan sebagai contoh bahasa/isyarat.
- Sediakan keadaan loading, kosong, error, dan mekanisme mencoba lagi yang sesuai. Kegagalan simpan harus terlihat; jangan tampilkan sukses sebelum server mengonfirmasi.
- Materi mengikuti metode kitabah dan sumber yang dicatat. Jangan mengubah orientasi gambar isyarat tanpa dasar sumber.
- Tandai data demonstrasi atau sintetis secara jelas; jangan sajikan sebagai data pengguna nyata.

## H. DEVELOPMENT WORKFLOW

- Kerjakan satu batch pada satu waktu dan patuhi ruang lingkup batch yang disetujui.
- Sebelum mengubah apa pun, periksa berkas terkait, BRD, desain yang disetujui, dan kontrak API yang relevan.
- Jika kebutuhan atau desain tidak cukup jelas, atau ditemukan kekurangan desain, jelaskan bukti dan dampaknya lalu tunggu persetujuan sebelum mengambil keputusan yang mengubah pengalaman pengguna.
- Setelah implementasi, jalankan pemeriksaan yang sesuai dengan perubahan dan lingkungan yang tersedia. Untuk Flutter, gunakan analisis dan tes yang relevan; untuk backend, jalankan tes terkait. Jangan mengklaim pemeriksaan yang tidak dijalankan.
- Audit setiap batch dengan `antislop-master` dan pastikan pemeriksaan kualitas lulus sebelum menyatakan batch selesai. Catat kegagalan atau batas verifikasi secara jujur.
- Jangan menyatakan fitur berhasil hanya karena UI, mock, atau build berhasil. Verifikasi alur dan integrasi yang diklaim, termasuk API bila relevan.
- Buat commit Git lokal hanya setelah batch lulus pemeriksaan yang diwajibkan dan bila tindakan tersebut termasuk ruang lingkup yang diizinkan. Jangan push ke GitHub tanpa persetujuan eksplisit.
- Jangan menjalankan migrasi, menginisialisasi toolchain, memasang dependency, atau mengubah data di luar ruang lingkup yang disetujui.

## I. REPORTING REQUIREMENTS

Pada akhir setiap batch, laporkan:

- Berkas yang dibuat atau diubah.
- Fitur yang diimplementasikan dan kebutuhan BRD terkait (ID FR/BR/OBJ/AT bila relevan).
- Tes dan pemeriksaan yang benar-benar dijalankan, termasuk lingkungan atau batasnya.
- Hasil PASS/FAIL berdasarkan bukti.
- Batasan dan risiko yang diketahui.
- Keputusan yang masih memerlukan persetujuan pengguna.

Jangan menyamakan dokumentasi kontrak dengan implementasi, build dengan integrasi yang berhasil, atau keberhasilan teknis dengan bukti efektivitas pendidikan.

## Keputusan BRD yang Belum Terselesaikan

Jangan mengisi keputusan berikut dengan asumsi. Minta keputusan tim saat diperlukan:

- OPEN-01: Bentuk login, kebutuhan email, dan pemulihan akun.
- OPEN-02: Daftar pasti item hijaiyah dan jumlah materi harakat/gabungan untuk pameran.
- OPEN-03: Revisi desain R-05 yang dikunci untuk implementasi.
- OPEN-04: Identitas/peran perangkat GitHub yang disebut Slop AI; jangan memasang atau menebak dependency sebelum repository diketahui.
- OPEN-05: Identitas tim dan mata kuliah.
- OPEN-06: Rincian teknis API, skema, port, dan perangkat uji.
