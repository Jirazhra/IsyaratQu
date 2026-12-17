# Tahap 6.3.4 — Finalisasi dan Ketersediaan Materi

Dokumen ini menggantikan kontrak telaah dan publikasi manual. Admin bertanggung jawab atas isi; backend tetap menjalankan validasi teknis sebelum materi tersedia. Validasi ini bukan persetujuan reviewer atau klaim pentashihan.

## Endpoint aktif

| Method | Endpoint | Role | Fungsi |
|---|---|---|---|
| POST | `/api/admin/materials/finalize` | Admin | Memvalidasi kelengkapan dan menyimpan materi sebagai tersedia |
| PUT | `/api/admin/materials/availability` | Admin | Mengaktifkan atau menonaktifkan materi yang sudah ada |

Endpoint lama untuk membuat telaah, mempublikasikan, dan menarik materi tidak lagi didaftarkan. Tabel `material_reviews` dan riwayatnya tidak dihapus.

## Finalisasi materi

Request JSON:

```json
{"material_id": 12}
```

Backend mengunci materi dan memvalidasi kategori, judul, tulisan Arab, petunjuk, media pengajaran yang terkait dan file-nya masih dapat dibaca, serta sumber dan nomor halaman. Kenali Harakat menerima minimal satu JPG/PNG atau MP4. Kenali Huruf, Gabungkan, dan Baca Bertahap memerlukan minimal satu JPG/PNG; video saja tidak memenuhi syarat pada kategori tersebut. Bila valid, status diubah menjadi `published` dan aktivitas Admin dicatat dalam transaksi. Jika ada persyaratan yang gagal, respons `422` menyertakan `errors` per bidang dan status ketersediaan tidak berubah.

Pembuatan informasi, upload media, serta penyimpanan rujukan tetap menggunakan endpoint masing-masing. Frontend baru memanggil finalisasi setelah semua permintaan itu berhasil. Kegagalan salah satu permintaan menghentikan alur sebelum finalisasi.

## Ketersediaan

Request JSON:

```json
{"material_id": 12, "available": false}
```

- `available: true` menjalankan validasi kelengkapan yang sama sebelum mengubah status menjadi `published`.
- `available: false` mengubah status menjadi `withdrawn` tanpa menghapus materi, media, rujukan, progres, atau riwayat.
- Pada UI Admin, `published` ditampilkan sebagai **Tersedia**; `draft` dan `withdrawn` sebagai **Tidak Tersedia**.
- Materi lama tidak tersedia tetap demikian sampai Admin memeriksa dan mengaktifkannya. Tidak ada publikasi massal.
- Edit materi yang tersedia mempertahankan status `published` selama validasi tetap terpenuhi. Kegagalan validasi membatalkan transaksi perubahan.

## Akses media dan pelajar

Daftar dan detail Admin memuat metadata media serta path endpoint file terproteksi. File gambar tetap diambil melalui `/api/material-media/file?id={media_id}` dengan Bearer Token. Untuk elemen video HTML yang tidak dapat mengirim Bearer Token, klien terautentikasi meminta `POST /api/material-media/stream-ticket` dengan `media_id`. Backend memeriksa izin pengguna dan menerbitkan path streaming bertanda tangan yang berlaku 30 menit. `GET` dan `HEAD /api/material-media/stream` memverifikasi tanda tangan/masa berlaku dan memeriksa ulang hak akses serta status materi pada setiap request, termasuk setiap Range request. Tiket hanya berlaku untuk media dan identitas/role yang ditandatangani; file tetap privat di luar direktori publik dan ticket key disimpan di `backend/storage/.media_stream_signing_key` (diabaikan oleh Git).

Endpoint file menerima satu byte range, menghasilkan `206 Partial Content`, `Content-Range`, `Content-Length`, `Content-Type`, dan `Accept-Ranges: bytes`; range tidak valid menghasilkan `416` dan `Content-Range: bytes */{size}`. `HEAD` mengembalikan metadata header tanpa body. Browser video memakai `preload=metadata`, bukan mengunduh seluruh MP4 sebagai Blob. Learner hanya dapat mengakses file dari materi `published`; perubahan status diperiksa kembali saat setiap request streaming.

## Keamanan dan respons

Semua endpoint memerlukan role Admin yang diverifikasi dari token. Identitas Admin berasal dari token, bukan payload. Respons umum: `200` berhasil, `401` sesi tidak valid, `403` role ditolak, `404` materi tidak ditemukan, `422` validasi gagal, dan `500` kesalahan server.
