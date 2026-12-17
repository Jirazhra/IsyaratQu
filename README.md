# IsyaratQu

Aplikasi pembelajaran Al-Qur'an Isyarat metode Kitabah. BRD proyek menjadi acuan kebutuhan; kemampuan kamera eksperimental tetap bukan penilaian belajar resmi.

## Teknologi

- Website: Flutter Web dan Dart.
- API: PHP 8.3+, PDO, Composer, dan MySQL 8.x.
- Lingkungan Windows yang digunakan tim: Laragon, PowerShell, dan VS Code.
- Backend ini adalah PHP/PDO biasa, bukan Laravel.

## Struktur proyek

```text
backend/       API, autentikasi, layanan, dokumentasi kontrak, dan media materi
database/      SQL schema untuk instalasi database baru
design/web/    screenshot referensi website
dataset/aasl/  manifest inventaris, skrip training, laporan dan artefak classifier
frontend/      aplikasi Flutter Web, aset runtime, model lokal, dan tes
harakat/       aset video/gambar harakat yang tersedia
BRD_*.txt      kebutuhan utama proyek
```

## Persyaratan

Untuk mengambil source, anggota tim dapat menjalankan:

```powershell
git clone https://github.com/Jirazhra/IsyaratQu.git
Set-Location .\IsyaratQu
```

- Windows 11 atau Windows yang dapat menjalankan Laragon.
- PHP 8.3 dengan ekstensi PDO MySQL dan `fileinfo`.
- Composer 2.
- MySQL 8.x.
- Flutter dan Dart sesuai batas versi pada `frontend/pubspec.yaml`.
- Chrome atau browser berbasis Chromium untuk webcam.

Periksa toolchain di terminal:

```powershell
php --version
php -m
composer --version
flutter --version
dart --version
```

Pastikan output `php -m` mencakup `PDO`, `pdo_mysql`, dan `fileinfo`.

## Menyiapkan database lokal

1. Jalankan MySQL melalui Laragon.
2. Dari root hasil clone, impor schema:

```powershell
mysql -u <akun-mysql-lokal> -p < database/isyaratqu_schema.sql
```

Schema membuat database `isyaratqu`, tabel, serta role `learner` dan `admin`. Perintah meminta password secara interaktif; jangan menaruh password pada command line atau repository.

Schema ini **tidak** memuat akun, kategori, materi, kuis, atau progres dari laptop pengembang. Setelah membuat akun Admin, materi dapat dikelola melalui aplikasi. Saat ini tidak ada halaman Admin untuk membuat kategori; endpoint kategori Admin yang tercantum di `backend/docs/API_CONTRACT_TAHAP_6_3_1.md` perlu digunakan untuk membuat kategori awal. Tidak ada publikasi data lama atau database lokal yang disertakan.

## Menyiapkan backend

```powershell
Set-Location .\backend
Copy-Item .env.example .env
composer install
```

Edit `backend/.env` secara lokal. Atur `DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, dan `DB_PASSWORD` sesuai MySQL setempat. File `.env` sengaja diabaikan Git. `APP_URL` pada contoh adalah `http://127.0.0.1:8000`.

Jalankan API dari direktori `backend`:

```powershell
php -d upload_max_filesize=50M -d post_max_size=60M -d max_execution_time=180 -d max_input_time=180 -S 127.0.0.1:8000 -t public public/index.php
```

Biarkan terminal ini terbuka. Periksa health API di `http://127.0.0.1:8000/api/health`.

Untuk membuat Admin pertama, gunakan skrip CLI resmi setelah database terpasang. Isi environment variable hanya pada sesi PowerShell lokal; jangan mencatat atau mengirim password:

```powershell
$env:ISYARATQU_ADMIN_USERNAME = Read-Host 'Username Admin'
$env:ISYARATQU_ADMIN_DISPLAY_NAME = Read-Host 'Nama tampilan Admin'
$securePassword = Read-Host 'Password Admin' -AsSecureString
$env:ISYARATQU_ADMIN_PASSWORD = [System.Net.NetworkCredential]::new('', $securePassword).Password
php .\scripts\create_first_admin.php
Remove-Item Env:ISYARATQU_ADMIN_USERNAME, Env:ISYARATQU_ADMIN_DISPLAY_NAME, Env:ISYARATQU_ADMIN_PASSWORD
$securePassword.Dispose()
```

Skrip hanya membuat Admin pertama jika belum ada dan menyimpan password sebagai hash. Learner dapat membuat akun melalui formulir registrasi. Tidak ada akun/password bawaan di repository.

## Menjalankan Flutter Web

Buka terminal kedua:

```powershell
Set-Location .\frontend
flutter pub get
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080 --no-web-resources-cdn --dart-define=ISYARATQU_API_BASE_URL=http://127.0.0.1:8000
```

Buka **`http://localhost:8080`** di browser. Backend hanya mengizinkan origin web lokal `http://localhost:8080`; jangan membuka aplikasi dengan origin `http://127.0.0.1:8080` karena origin tersebut berbeda bagi aturan CORS.

Untuk port API lain, ubah `APP_URL`, konfigurasi CORS di `backend/public/index.php`, dan `ISYARATQU_API_BASE_URL` secara konsisten pada lingkungan lokal. Jangan commit konfigurasi rahasia.

## Login dan alur awal

- Learner: buat akun melalui **Daftar**, lalu login.
- Admin: buat Admin pertama dengan skrip CLI di atas, lalu login.
- Schema awal tidak berisi kategori maupun materi. Aplikasi dapat dijalankan, tetapi fitur belajar memerlukan kategori yang dibuat melalui endpoint Admin dan konten yang dibuat/diunggah Admin terlebih dahulu.
- Materi dan versi kuis yang valid diterbitkan otomatis setelah penyimpanan final dikonfirmasi backend (FR-20); tidak ada proses telaah manual.
- Menu materi learner berada di **Belajar**. Materi terbit berasal dari API; repository ini tidak membawa dump database lokal.

## Webcam dan classifier

Latihan meminta izin kamera browser setelah pengguna memilih materi. Buka lewat `localhost`, berikan izin kamera, dan pastikan tidak ada aplikasi lain yang sedang memakai perangkat. Kamera dapat ditolak oleh browser atau kebijakan perangkat.

Model Random Forest 28 kelas, konfigurasi preprocessing 81 fitur, dan asset MediaPipe runtime disertakan pada frontend. Prediksi lokal diberi label prototipe eksperimental dan distabilkan sebelum ditampilkan; hasilnya tidak disimpan sebagai progres resmi. Model berjalan dari aset repository dan tidak memerlukan server Python saat aplikasi digunakan.

Data gambar mentah AASL tidak disertakan karena lisensi redistribusinya belum terverifikasi. Karena itu, training ulang memerlukan dataset yang diperoleh secara sah secara terpisah; model yang sudah ada tetap disertakan untuk runtime.

## Pengujian

Flutter:

```powershell
Set-Location .\frontend
flutter test --no-pub
flutter analyze --no-pub
flutter build web --release --no-wasm-dry-run
```

PHP lint:

```powershell
Set-Location ..
Get-ChildItem backend\config, backend\public, backend\routes, backend\src, backend\tests, backend\scripts -Filter *.php -Recurse |
  ForEach-Object { php -l $_.FullName }
```

Tes integrasi PHP tertentu membaca `backend/.env` dan membuat/menghapus data uji sementara. Jalankan hanya pada database uji terpisah yang dapat dipulihkan, bukan database berisi data yang ingin dipertahankan. Jangan jalankan skrip `cleanup_*` terhadap database kerja tanpa memeriksa isinya.

## Dokumen API

Kontrak API berada di `backend/docs/`, termasuk `API_CONTRACT_TAHAP_6_3_1.md` sampai `API_CONTRACT_TAHAP_6_3_4.md`, kontrak learning/quiz Tahap 7, dan dashboard Admin Tahap 8. Backend dan implementasi aktual tetap perlu diperiksa bersama dokumen kontrak saat mengubah integrasi.

## Port dan troubleshooting

Port default lokal: API `8000`, Flutter Web `8080`, MySQL `3306`.

Periksa pemakai port di PowerShell:

```powershell
Get-NetTCPConnection -State Listen -LocalPort 8000,8080,3306 -ErrorAction SilentlyContinue
```

Jangan hentikan proses yang tidak dikenal. Jika port 8080 atau 8000 sibuk, identifikasi proses terlebih dahulu. Jika API dapat dibuka langsung tetapi browser melaporkan CORS, pastikan aplikasi dibuka pada `http://localhost:8080` dan backend berjalan pada alamat sesuai `APP_URL` serta `ISYARATQU_API_BASE_URL`.

## Batas paket yang dipublikasikan

Repository menyertakan source aplikasi, schema, dokumentasi proyek, aset aplikasi, screenshot `design/web`, media materi yang berada di `backend/storage/materials`, serta model runtime. Berkas `.env`, database lokal, `_backup`, cache/build, ZIP backup, PDF dan ekstrak teks sumber, data mentah AASL, serta baris fitur hasil ekstraksi tidak disertakan. PDF dan dataset pihak ketiga tidak dipublikasikan karena izin redistribusinya belum terverifikasi.

Frontend saat ini disiapkan sebagai Flutter Web. Folder platform Android tidak tersedia pada source yang diaudit ini; langkah menjalankan Android belum dapat dijanjikan dari paket saat ini.
