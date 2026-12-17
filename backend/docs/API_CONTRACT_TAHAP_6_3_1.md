# ISYARATQU - API CONTRACT
## Tahap 6.3.1 - Category Management

Versi: 1.0
Status: Rancangan
Acuan: BRD IsyaratQu v0.1

### 1. Base URL

http://127.0.0.1:8000

Seluruh endpoint privat menggunakan:
Authorization: Bearer {access_token}

Content-Type: application/json

### 2. Daftar Endpoint

| Method | Endpoint | Role |
|---|---|---|
| GET | /api/categories | Admin, Learner |
| GET | /api/admin/categories | Admin |
| POST | /api/admin/categories | Admin |
| PUT | /api/admin/categories | Admin |

### 3. GET /api/categories

Tujuan:
Mengambil kategori pembelajaran untuk halaman Belajar.

Akses:
Admin dan Learner.

Response:
{
  "success": true,
  "message": "Kategori berhasil diambil.",
  "data": {
    "categories": [
      {
        "id": 1,
        "parent_id": null,
        "name": "Huruf Hijaiyah",
        "slug": "huruf-hijaiyah",
        "description": "Materi pengenalan huruf hijaiyah.",
        "display_order": 1,
        "published_material_count": 10
      }
    ],
    "total": 1
  }
}

Aturan:
- Urutkan berdasarkan display_order.
- Jumlah materi untuk Learner hanya menghitung materi published.
- Jangan mengembalikan data materi draft atau withdrawn.

### 4. GET /api/admin/categories

Tujuan:
Mengambil seluruh kategori untuk dashboard Admin.

Akses:
Admin saja.

Data meliputi:
- Identitas kategori.
- Parent category.
- Nama dan slug.
- Deskripsi.
- Urutan tampilan.
- Jumlah materi berdasarkan status publikasi.

### 5. POST /api/admin/categories

Tujuan:
Membuat kategori baru.

Akses:
Admin saja.

Request:
{
  "name": "Harakat",
  "slug": "harakat",
  "description": "Materi pengenalan harakat.",
  "parent_id": null,
  "display_order": 2
}

Validasi:
- name wajib dan maksimal 100 karakter.
- slug wajib, unik, dan maksimal 120 karakter.
- parent_id boleh null atau harus merujuk kategori yang tersedia.
- display_order berupa bilangan bulat tidak negatif.
- description boleh kosong.

Status awal:
Kategori langsung tersimpan sebagai kategori aktif.
Status publikasi materi tetap diatur melalui tabel materials.

### 6. PUT /api/admin/categories

Tujuan:
Memperbarui kategori.

Akses:
Admin saja.

Request:
{
  "category_id": 1,
  "name": "Huruf Hijaiyah",
  "slug": "huruf-hijaiyah",
  "description": "Pengenalan huruf hijaiyah.",
  "parent_id": null,
  "display_order": 1
}

Validasi:
- category_id wajib dan harus tersedia.
- Slug tidak boleh digunakan kategori lain.
- Parent tidak boleh menyebabkan hubungan melingkar.
- Field mengikuti batasan database.

### 7. Format Respons

Berhasil:
{
  "success": true,
  "message": "Operasi berhasil.",
  "data": {}
}

Gagal:
{
  "success": false,
  "message": "Terjadi kesalahan.",
  "errors": {}
}

HTTP Status:
200 = Berhasil mengambil atau memperbarui.
201 = Berhasil membuat kategori.
400 = Permintaan tidak valid.
401 = Belum terautentikasi.
403 = Tidak memiliki hak akses.
404 = Data tidak ditemukan.
409 = Konflik data, misalnya slug duplikat.
422 = Validasi gagal.
500 = Kesalahan server.

### 8. Aturan Keamanan

- Seluruh endpoint Admin wajib menggunakan autentikasi.
- Learner dilarang mengelola kategori.
- Validasi dilakukan di backend.
- Gunakan prepared statements PDO.
- Jangan menerima user_id atau role dari frontend sebagai identitas Admin.
- Slug harus diperiksa keunikannya di database.

### 9. Batasan Fitur

- Tidak menyediakan penghapusan kategori pada tahap ini.
- Penghapusan kategori tidak termasuk kebutuhan eksplisit BRD.
- Foreign key materials.category_id menggunakan RESTRICT.
- Kategori tidak boleh menghapus atau mengubah riwayat pembelajaran.
- Tidak menambahkan kategori contoh ke database produksi.

### 10. Acuan Implementasi

BRD:
FR-03, FR-17, FR-20.

Database:
categories.

Kolom aktual:
id, parent_id, name, slug, description,
display_order, created_at, updated_at.

Dokumen ini merupakan rancangan kontrak,
bukan bukti bahwa endpoint telah diimplementasikan.
