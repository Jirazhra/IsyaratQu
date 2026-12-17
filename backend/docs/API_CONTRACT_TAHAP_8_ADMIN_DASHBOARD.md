# ISYARATQU - API CONTRACT
## Dashboard Admin

Versi: 1.0
Status: Implementasi dashboard awal
Acuan kebutuhan: BRD IsyaratQu v0.1, S-09, FR-19, FR-22
Acuan data: skema MySQL IsyaratQu yang telah diterapkan pada backend

---

## 1. Endpoint

| Method | Endpoint | Role |
|---|---|---|
| GET | `/api/admin/dashboard` | Admin |

Autentikasi wajib menggunakan:

`Authorization: Bearer {access_token}`

Hak akses endpoint harus didaftarkan pada `config/permissions.php`. Learner tidak boleh mengakses endpoint ini.

## 2. Tujuan

Mengambil satu ringkasan agregat untuk halaman Dashboard Admin tanpa mengirim password, token, atau data pribadi yang tidak diperlukan.

## 3. Definisi Ringkasan

- `total_materials`: seluruh baris pada tabel `materials`, termasuk status `draft`, `published`, dan `withdrawn`.
- `total_quizzes`: seluruh kuis pada tabel `quizzes`.
- `total_learners`: jumlah akun berbeda yang memiliki role `learner`.
- `total_practice_sessions`: jumlah sesi pada `practice_sessions` yang dimiliki akun dengan role `learner`.
- `recent_materials`: maksimal tiga materi yang paling baru diperbarui, diurutkan berdasarkan `updated_at DESC`, lalu `id DESC`.

Angka ringkasan berasal dari query database. Frontend tidak boleh mengganti kegagalan API dengan angka contoh atau data sintetis.

## 4. Bentuk Respons

```json
{
  "success": true,
  "message": "Ringkasan dashboard Admin berhasil diambil.",
  "data": {
    "summary": {
      "total_materials": 0,
      "total_quizzes": 0,
      "total_learners": 0,
      "total_practice_sessions": 0
    },
    "recent_materials": [
      {
        "id": 1,
        "title": "Judul materi",
        "category_name": "Nama kategori",
        "publication_status": "draft",
        "content_version": 1,
        "updated_at": "2026-12-16 10:00:00"
      }
    ]
  }
}
```

Nilai pada contoh respons hanya menjelaskan bentuk data, bukan data aktual atau data seed.

## 5. Status ketersediaan materi

Dashboard mengembalikan status internal materi tanpa metadata telaah. UI menampilkan `published` sebagai **Tersedia** dan `draft` atau `withdrawn` sebagai **Tidak Tersedia**. Ketersediaan ditentukan oleh finalisasi tervalidasi dan kontrol Admin, bukan riwayat reviewer.

## 6. Batasan

- Endpoint hanya membaca data dan tidak mengubah database.
- Tidak membuat tabel atau kolom baru.
- Tidak menampilkan password hash, token, atau data sensitif akun.
- Tidak menganggap jumlah sesi praktik sebagai skor atau penilaian ketepatan.
- Jika API gagal, frontend menampilkan keadaan error dan tombol coba lagi.
- Perubahan isi materi mengikuti finalisasi dan kontrol ketersediaan pada API Contract Tahap 6.3.4.
