# Konfigurasi PHP untuk upload media IsyaratQu

Batas aplikasi:
- Gambar JPEG/PNG/WebP: 5 MB per file.
- Video MP4: 50 MB per file.
- Batas request multipart: 60 MB agar ada ruang untuk metadata multipart.

## Server lokal PHP built-in

Hentikan server PHP yang sedang berjalan, lalu jalankan dari folder `backend`:

```powershell
$php = 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe'
& $php `
  -d upload_max_filesize=50M `
  -d post_max_size=60M `
  -d max_execution_time=180 `
  -d max_input_time=180 `
  -S 127.0.0.1:8000 -t public public/index.php
```

Biarkan terminal server tetap terbuka. Jika PHP CLI yang digunakan berbeda, sesuaikan path `$php`.

## Hosting

Atur konfigurasi PHP hosting setidaknya:

```ini
file_uploads = On
upload_max_filesize = 50M
post_max_size = 60M
max_execution_time = 180
max_input_time = 180
```

Pastikan `backend/storage/materials` dapat ditulis oleh proses PHP dan tidak dipetakan sebagai direktori publik. Jangan menaruh file media di `public/`.

## Catatan

Batas aplikasi tetap memvalidasi ukuran file aktual dan MIME dari isi file. Pengaturan PHP yang lebih besar tidak memperluas batas aplikasi 50 MB untuk video.
