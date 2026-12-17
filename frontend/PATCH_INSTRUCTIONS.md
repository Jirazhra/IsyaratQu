# Patch Prototipe Validasi Alif — IsyaratQu

Patch ini menambahkan uji pengenalan awal untuk gerakan Alif pada halaman Latihan.

## Sebelum memasang

1. Buat salinan/backup folder `frontend` milikmu.
2. Pastikan Flutter SDK minimal 3.44. Jalankan:

```powershell
flutter --version
```

Jika versinya lebih rendah dari 3.44, jangan lanjutkan dulu; kirimkan hasil perintah tersebut agar dependency disesuaikan.

## Pasang patch

Ekstrak ZIP ini ke folder utama proyek `D:\IsyaratQu` dan pilih **Replace/Timpa** untuk file yang sama. ZIP hanya berisi file yang diubah atau ditambahkan, bukan seluruh source proyek.

## Siapkan model dan runtime lokal

Buka PowerShell:

```powershell
cd D:\IsyaratQu\frontend
flutter pub get
dart run mediapipe_core:bundle_models
dart run mediapipe_core:web_runtime web/mediapipe
```

Dua perintah terakhir mengunduh model Gesture Recognizer dan runtime WASM resmi, lalu menyimpannya ke proyek. Internet hanya dibutuhkan saat menyiapkan aset tersebut. Setelah selesai, runtime dipanggil dari folder lokal `web/mediapipe`, bukan CDN.

`flutter pub get` akan memperbarui `pubspec.lock` sesuai dependency yang dipasang.

## Jalankan ulang aplikasi

Hentikan proses Flutter Web yang lama dengan `Ctrl+C` pada terminal yang menjalankannya, kemudian:

```powershell
cd D:\IsyaratQu\frontend
flutter run -d chrome --web-port=8080
```

Backend tidak perlu dihentikan atau diubah.

## Uji awal

1. Login sebagai learner.
2. Buka materi huruf Alif yang menggunakan gambar statis.
3. Masuk ke Latihan dan aktifkan kamera.
4. Pastikan preview tetap mirror.
5. Tunjukkan satu tangan dengan posisi Alif yang sama seperti gambar.
6. Tunggu status pemeriksaan muncul. Sistem memerlukan dua hasil stabil sebelum menampilkan kecocokan atau saran perbaikan.
7. Coba bentuk tangan lain dan coba keluarkan tangan dari area kamera.

## Batasan penting

- Batch ini hanya prototipe Alif dengan kategori umum `Thumb_Up` dari model MediaPipe, bukan model khusus Kitabah.
- Huruf Ba, Ta, Jim, Dal, dan gerakan Kenali Harakat belum dinilai.
- Hasil tidak disimpan ke database dan tidak masuk halaman Progres pada batch ini. Backend tetap mencatat sesi sebagai `not_assessed`.
- Frame kamera diproses di memori browser dan tidak diunggah/disimpan.
- Jangan menyatakan fitur ini sebagai akurasi resmi sebelum diuji dengan beberapa peraga dan kondisi kamera.
