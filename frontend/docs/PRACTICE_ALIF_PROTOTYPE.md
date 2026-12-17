# Prototipe Pemeriksaan Gerakan Alif

Status: prototipe teknis, belum menjadi penilaian belajar resmi.

## Tujuan batch

Menguji apakah kamera web dapat mengenali bentuk tangan Alif pada materi huruf statis. Gambar Alif yang disetujui tim menjadi acuan visual. Pemeriksaan awal menggunakan kategori `Thumb_Up` dari model Gesture Recognizer bawaan MediaPipe.

## Batasan

- Hanya aktif untuk materi yang judulnya mengandung `Alif` atau teks Arabnya diawali huruf Alif, memiliki media gambar, dan tidak memiliki media video.
- Belum menilai Ba, Ta, Jim, Dal, atau gerakan harakat.
- Kategori `Thumb_Up` adalah gestur umum dari model bawaan, bukan model yang dilatih khusus menggunakan metode Kitabah IsyaratQu.
- Ambang 0,65 dan 0,60 hanya ambang teknis prototipe untuk menahan hasil yang terlalu lemah. Angka ini bukan klaim akurasi dan belum divalidasi pada anak-anak atau beberapa peraga.
- Dua hasil berurutan diperlukan sebelum UI menampilkan status cocok atau perlu diperbaiki.
- Hasil prototipe tidak dikirim ke backend dan tidak mengubah `assessment_status` sesi. Sesi tetap `not_assessed` sampai model khusus dan evaluasi disetujui.
- Frame kamera hanya diproses sementara di memori perangkat. Tidak ada foto/video mentah yang diunggah atau disimpan.

## Menyiapkan runtime lokal

Dari folder `frontend`:

```powershell
flutter pub get
dart run mediapipe_core:bundle_models
dart run mediapipe_core:web_runtime web/mediapipe
```

Perintah pertama memasang dependency. Dua perintah berikutnya menyiapkan model dan runtime web di dalam proyek agar browser tidak perlu mengambil model/WASM dari CDN saat digunakan.

Kemudian mulai ulang Flutter Web:

```powershell
flutter run -d chrome --web-port=8080
```

## Uji manual awal

1. Buka materi huruf Alif yang memiliki gambar.
2. Masuk ke halaman Latihan dan aktifkan kamera.
3. Pastikan preview kamera tetap mirror.
4. Tampilkan satu tangan secara utuh di depan kamera.
5. Praktikkan bentuk Alif sesuai gambar.
6. Periksa apakah pesan berubah menjadi `Gerakan cocok dengan contoh Alif`.
7. Coba bentuk tangan lain. Hasil harus meminta perbaikan atau menyatakan belum dapat dinilai, bukan mengklaim akurasi pasti.
8. Matikan kamera dan pastikan indikator pengenalan berhenti.

## Pekerjaan lanjutan

Sebelum hasil disimpan sebagai progres, tim perlu menguji berulang pada beberapa peraga dan kondisi kamera, menyetujui pemetaan materi, lalu merancang API/database untuk menyimpan status penilaian yang benar-benar terverifikasi.
