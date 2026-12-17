# ISYARATQU - API CONTRACT
## Tahap 6.3.3 - Media dan Referensi Materi

Versi: 1.1  
Status: Disesuaikan untuk implementasi  
Acuan: BRD IsyaratQu v0.1 (pemetaan FR/BR mengikuti kontrak yang tersedia)

## 1. Autentikasi dan penyimpanan

Semua endpoint memerlukan Bearer Token. Endpoint Admin hanya dapat digunakan role `admin`. File disimpan di luar direktori `public`, pada `backend/storage/materials/{material_id}/`. Nama file dibuat acak oleh backend. File tidak disajikan melalui akses filesystem langsung; aplikasi mengalirkannya melalui endpoint terautentikasi.

## 2. Keputusan media

| Jenis | Format yang diterima | Batas ukuran |
|---|---|---:|
| Gambar | JPEG, PNG, WebP | 5 MB per file |
| Video | MP4 | **50 MB per file** |

Video diunggah langsung ke backend menggunakan `multipart/form-data`. Kenali Harakat dapat memakai minimal satu JPG/PNG atau MP4 sebagai media pengajaran wajib. Pada Kenali Huruf, Gabungkan, dan Baca Bertahap, video bersifat tambahan dan tidak menggantikan persyaratan minimal satu gambar. Gambar/video yang gagal validasi tidak disimpan ke database.

Batas gambar 5 MB dan format JPEG/PNG/WebP merupakan konfigurasi implementasi awal dari rekomendasi teknis. Batas video 50 MB dan upload langsung merupakan keputusan yang telah disetujui.

## 3. Endpoint media

| Method | Endpoint | Role | Fungsi |
|---|---|---|---|
| GET | `/api/material-media?material_id=1` | Admin, Learner | Media materi terbit |
| GET | `/api/admin/material-media?material_id=1` | Admin | Semua media materi |
| POST | `/api/admin/material-media` | Admin | Upload gambar/video |
| PUT | `/api/admin/material-media` | Admin | Ubah metadata media |
| GET | `/api/material-media/file?id=1` | Admin, Learner | Streaming file terautentikasi |

### 3.1 GET media Learner

Hanya media milik materi berstatus `published` yang dapat diambil. Urutan `display_order ASC, id ASC`. Learner tidak dapat mengambil media draft/withdrawn.

### 3.2 GET media Admin

Admin dapat melihat media dari seluruh status materi. Path yang dikembalikan adalah URL aplikasi, misalnya `/api/material-media/file?id=12`, bukan path absolut server.

### 3.3 POST upload media

Format: `multipart/form-data`.

Field:
- `material_id` (wajib)
- `media_file` (wajib; satu file per request)
- `caption` (opsional, maksimal 255 karakter)
- `alt_text` (opsional, maksimal 255 karakter; terutama untuk gambar)
- `display_order` (opsional, bilangan bulat tidak negatif)
- `is_primary` (opsional, boolean)

Backend menentukan `media_type`, `file_path`, ekstensi, nama file, dan lokasi penyimpanan. Backend memeriksa ukuran aktual, MIME dari isi file, serta signature dasar MP4. Ekstensi/nama file dari pengguna tidak dipercaya.

Jika `is_primary=true`, media utama sebelumnya untuk materi yang sama dinonaktifkan dalam transaksi. Upload dan insert metadata dikelola bersama; jika insert/log/transaksi gagal setelah file dipindahkan, file baru dihapus kembali agar tidak menjadi file yatim.

Batas request HTTP disiapkan hingga 60 MB untuk memberi ruang multipart boundary bagi file video 50 MB. Konfigurasi PHP server harus mengizinkan `upload_max_filesize=50M` dan `post_max_size=60M`.

### 3.4 PUT metadata media

Request JSON:

```json
{
  "media_id": 12,
  "caption": "Demonstrasi isyarat huruf Alif",
  "alt_text": "Posisi tangan untuk huruf Alif",
  "display_order": 1,
  "is_primary": true
}
```

Field yang tidak dikirim dipertahankan. Endpoint ini tidak mengganti file. Penggantian file dan penghapusan permanen tidak disediakan pada versi ini.

### 3.5 GET file media

Endpoint `/api/material-media/file?id={media_id}` memerlukan Bearer Token. Admin dapat mengakses file semua status; Learner hanya file dari materi `published`. Server mengirim MIME yang sesuai, `X-Content-Type-Options: nosniff`, `Cache-Control: private, no-store`, dan `Accept-Ranges: bytes`. Permintaan byte-range tunggal didukung agar pemutar video dapat melakukan seek.

File tidak boleh dapat diakses dengan URL statis dari folder `storage`.

## 4. Endpoint referensi

| Method | Endpoint | Role |
|---|---|---|
| GET | `/api/material-references?material_id=1` | Admin, Learner |
| GET | `/api/admin/material-references?material_id=1` | Admin |
| POST | `/api/admin/material-references` | Admin |
| PUT | `/api/admin/material-references` | Admin |

Learner hanya melihat referensi dari materi `published`. Admin dapat melihat seluruh referensi materi. Urutan berdasarkan `id ASC`.

### 4.1 POST referensi

Field JSON:
- `material_id` wajib dan valid.
- `source_title` wajib, maksimal 255 karakter.
- `institution` opsional, maksimal 150 karakter.
- `publication_year` opsional, tahun MySQL 1901–2155.
- `page_number` opsional, maksimal 30 karakter.
- `notes` opsional.

### 4.2 PUT referensi

Menggunakan `reference_id`. Field yang tidak dikirim dipertahankan. `material_id` tidak dapat dipindahkan melalui endpoint update.

## 5. Integrasi detail materi

`GET /api/materials?id=1` dan `GET /api/admin/materials?id=1` mengembalikan `material`, `media`, dan `references`. Array tetap tersedia meskipun kosong. Learner hanya memperoleh detail materi `published`; Admin dapat memperoleh seluruh status.

## 6. Versi konten dan ketersediaan

Setiap perubahan konten media (upload atau perubahan metadata) menaikkan `materials.content_version`. Materi yang sudah tersedia tetap `published` selama masih memenuhi validasi lengkap. Materi tidak tersedia tetap tidak tersedia sampai diaktifkan Admin. Riwayat review historis, jika ada, tetap berada di database dan tidak digunakan untuk menentukan ketersediaan.

## 7. Keamanan dan batasan

- Semua operasi database menggunakan PDO prepared statements.
- File disimpan di luar `public` dengan nama acak.
- Validasi dilakukan berdasarkan isi file, bukan nama/ekstensi dari browser.
- Tidak menerima `file_path` dari frontend.
- Tidak menyediakan endpoint delete atau replace file pada versi ini.
- Media yang dipakai untuk memenuhi syarat publikasi harus masih tersedia sebagai file dan terkait ke `material_id` yang benar.
- Kenali Harakat menerima minimal satu gambar JPG/PNG atau video MP4; video dapat menjadi satu-satunya media pengajaran untuk kategori ini.
- Kenali Huruf, Gabungkan, dan Baca Bertahap tetap memerlukan minimal satu gambar JPG/PNG; video tidak menggantikan gambar pada kategori tersebut.
- Tidak ada sistem penilaian gerakan otomatis dalam fitur media.

## 8. HTTP status

200 berhasil; 201 upload/tambah berhasil; 400 JSON tidak valid; 401 autentikasi diperlukan; 403 akses ditolak; 404 objek/file tidak ditemukan; 413 file/request terlalu besar; 415 format tidak didukung; 422 validasi gagal; 500 kesalahan server.

## 9. Pemetaan kebutuhan

Mengikuti pemetaan kontrak sebelumnya: FR-05, FR-06, FR-17, BR-01, BR-02, dan BR-03.

Dokumen ini adalah kontrak API; implementasi dan pengujian aktual dicatat terpisah.
