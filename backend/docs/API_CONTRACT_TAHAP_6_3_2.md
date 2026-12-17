# ISYARATQU - API CONTRACT
## Tahap 6.3.2 - Material Management

Versi: 1.1  
Status: Disesuaikan untuk implementasi  
Acuan: BRD IsyaratQu v0.1 (pemetaan FR/BR mengikuti kontrak yang tersedia)

### 1. Base URL dan autentikasi

Base URL lokal: `http://127.0.0.1:8000`  
Endpoint privat menggunakan `Authorization: Bearer {access_token}`.  
Endpoint JSON menggunakan `Content-Type: application/json`.

### 2. Endpoint

| Method | Endpoint | Role | Fungsi |
|---|---|---|---|
| GET | `/api/materials` | Admin, Learner | Daftar materi terbit |
| GET | `/api/materials?id=1` | Admin, Learner | Detail materi terbit |
| GET | `/api/admin/materials` | Admin | Daftar seluruh materi |
| GET | `/api/admin/materials?id=1` | Admin | Detail seluruh status materi |
| POST | `/api/admin/materials` | Admin | Membuat materi |
| PUT | `/api/admin/materials` | Admin | Memperbarui materi |

### 3. GET `/api/materials`

Query opsional: `category_id`.

Aturan:
- Hanya `publication_status = published` yang dikembalikan.
- Pemilihan materi tidak harus mengikuti penyelesaian materi sebelumnya.
- Urutan `display_order ASC, id ASC`.
- `category_id` harus berupa ID kategori yang tersedia.
- Data `draft` dan `withdrawn` tidak boleh terlihat oleh Learner.

### 4. GET `/api/materials?id=1`

Learner hanya dapat mengambil materi `published`; materi lain atau ID yang tidak tersedia menghasilkan 404. Respons detail berisi `material`, `media`, dan `references`. Array media/referensi tetap dikembalikan sebagai array kosong jika belum tersedia.

### 5. Endpoint Admin

`GET /api/admin/materials` menerima query opsional:
- `category_id`
- `publication_status`: `draft`, `published`, atau `withdrawn`.

Admin dapat melihat seluruh status internal. Daftar Admin mengembalikan `media` beserta `media_summary`; detail Admin juga mengembalikan referensi. Field versi tetap tersedia untuk pelacakan perubahan, bukan alur telaah.

### 6. POST `/api/admin/materials`

Request JSON:

```json
{
  "category_id": 1,
  "title": "Huruf Alif",
  "arabic_text": "Ø§",
  "description": "Pengenalan huruf Alif.",
  "instruction": "Perhatikan contoh gambar isyarat.",
  "display_order": 1
}
```

Validasi:
- `category_id` wajib dan harus tersedia.
- `title` wajib, maksimal 150 karakter.
- `arabic_text` dapat belum diisi selama penyusunan, maksimal 100 karakter; wajib diisi sebelum finalisasi.
- `description` boleh kosong. `instruction` wajib sebelum finalisasi.
- `display_order` bilangan bulat tidak negatif.

Aturan backend:
- `created_by` diambil dari token Admin.
- Status awal selalu `draft`.
- `published_at` awal selalu `NULL`.
- Frontend tidak dapat menentukan `created_by`, status, versi, atau tanggal publikasi.
- `content_version` dimulai dari default database (1).

### 7. PUT `/api/admin/materials`

Request JSON menggunakan `material_id` dan field yang ingin diperbarui. Field yang tidak dikirim mempertahankan nilai sebelumnya. `created_by`, `publication_status`, `published_at`, dan `content_version` tidak dapat diubah oleh frontend.

Setiap perubahan konten yang benar-benar mengubah nilai akan menaikkan `content_version` satu tingkat. Jika materi yang tersedia tetap lengkap setelah perubahan valid, statusnya tetap `published`. Materi yang tidak tersedia tetap tidak tersedia sampai Admin mengaktifkannya melalui endpoint ketersediaan. Riwayat aktivitas lama tidak dihapus.

### 8. Detail materi

`GET /api/materials?id=1` menghasilkan:

```json
{
  "success": true,
  "message": "Detail materi berhasil diambil.",
  "data": {
    "material": {},
    "media": [],
    "references": []
  }
}
```

Setiap media menyediakan `file_path` berupa URL endpoint media terlindungi, bukan path filesystem.

### 9. HTTP status

| Status | Makna |
|---|---|
| 200 | Pengambilan atau pembaruan berhasil |
| 201 | Materi berhasil dibuat |
| 400 | JSON tidak valid |
| 401 | Autentikasi diperlukan |
| 403 | Hak akses ditolak |
| 404 | Materi/kategori tidak ditemukan |
| 409 | Konflik status |
| 413 | Request terlalu besar |
| 415 | Content-Type tidak didukung |
| 422 | Validasi gagal |
| 500 | Kesalahan server |

### 10. Aturan bisnis dan keamanan

- Learner hanya melihat materi `published`.
- Admin wajib terautentikasi.
- Semua query menggunakan PDO prepared statements.
- Materi tidak dihapus permanen pada tahap ini.
- Mengakses detail materi tidak otomatis menyelesaikan progres.
- Progres pembelajaran dikelola oleh modul terpisah.
- Materi baru tetap tidak tersedia selama penyusunan. Frontend memanggil finalisasi setelah informasi, media, dan rujukan tersimpan. Backend memvalidasi judul, teks Arab, petunjuk, media yang file-nya masih tersedia, sumber dan halaman rujukan; bila lolos, materi menjadi `published` secara transaksional. Kenali Harakat menerima minimal satu JPG/PNG atau MP4. Kenali Huruf, Gabungkan, dan Baca Bertahap tetap memerlukan minimal satu JPG/PNG; video pada kategori tersebut bersifat tambahan. `published` berarti Tersedia; `draft` dan `withdrawn` berarti Tidak Tersedia. Pengaktifan ulang memakai validasi yang sama.
- Penarikan materi tidak menghapus progres maupun riwayat praktik/kuis.

### 11. Pemetaan database

`materials`: `id`, `category_id`, `created_by`, `title`, `arabic_text`, `description`, `instruction`, `display_order`, `publication_status`, `content_version`, `published_at`, `created_at`, `updated_at`.

Relasi:
- `materials.category_id -> categories.id`
- `materials.created_by -> users.id`

### 12. Pemetaan kebutuhan

Mengikuti pemetaan kontrak sebelumnya: FR-03, FR-04, FR-05, FR-17, FR-20, BR-01, BR-02, BR-04, dan BR-10.

Dokumen ini adalah kontrak API. Implementasi dan pengujian aktual dicatat terpisah.

