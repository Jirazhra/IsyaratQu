# ISYARATQU - API CONTRACT
## Tahap 7 - Learning Management, Practice, Quiz Management, dan Quiz Attempts

Versi: 1.0  
Status: Kontrak implementasi Batch 7  
Acuan: BRD IsyaratQu v0.1, khususnya FR-07 sampai FR-16, FR-18, FR-19, FR-22, BR-04 sampai BR-13, dan AT-05 sampai AT-09.

---

## 1. Konvensi API

Base URL lokal:

```text
http://127.0.0.1:8000
```

Format JSON:

```http
Content-Type: application/json
Authorization: Bearer {access_token}
```

Semua endpoint pada kontrak ini memerlukan autentikasi. Hak akses diperiksa melalui `config/permissions.php`. ID pengguna selalu diambil dari token, bukan dari payload Learner.

Format respons mengikuti kontrak backend yang sudah digunakan:

```json
{
  "success": true,
  "message": "Pesan hasil proses.",
  "data": {}
}
```

---

## 2. Daftar Endpoint

### 2.1 Learning dan Practice

| Method | Endpoint | Role | Fungsi |
|---|---|---|---|
| GET | `/api/learning/progress` | Learner | Ringkasan materi, kuis, dan praktik milik sendiri |
| GET | `/api/learning/material-progress` | Learner | Daftar progres materi published |
| GET | `/api/learning/material-progress?material_id=1` | Learner | Progres satu materi |
| POST | `/api/learning/material-progress/open` | Learner | Mencatat materi mulai dipelajari |
| POST | `/api/learning/material-progress/complete` | Learner | Menandai materi selesai secara eksplisit |
| GET | `/api/practice-sessions` | Learner | Riwayat praktik milik sendiri |
| GET | `/api/practice-sessions?material_id=1` | Learner | Riwayat praktik untuk satu materi |
| POST | `/api/practice-sessions` | Learner | Memulai sesi praktik |
| POST | `/api/practice-sessions/end` | Learner | Mengakhiri sesi praktik sendiri |
| GET | `/api/admin/learning/progress?user_id=1` | Admin | Melihat laporan progres satu pengguna |

### 2.2 Quiz Management

| Method | Endpoint | Role | Fungsi |
|---|---|---|---|
| GET | `/api/quizzes` | Learner | Daftar kuis dengan versi published |
| GET | `/api/quizzes?id=1` | Learner | Detail kuis published tanpa kunci jawaban |
| GET | `/api/admin/quizzes` | Admin | Daftar semua kuis dan versi terakhir |
| GET | `/api/admin/quizzes?id=1` | Admin | Detail kuis, semua versi, pertanyaan, opsi, dan kunci |
| POST | `/api/admin/quizzes` | Admin | Membuat kuis dan versi kerja internal pertama |
| PUT | `/api/admin/quizzes` | Admin | Memperbarui metadata kuis |
| POST | `/api/admin/quiz-versions` | Admin | Membuat versi kerja internal baru |
| POST | `/api/admin/quiz-versions/finalize` | Admin | Memvalidasi dan membuat versi kuis tersedia dalam satu transaksi |
| POST | `/api/admin/questions` | Admin | Menambahkan pertanyaan dan opsi |
| PUT | `/api/admin/questions` | Admin | Memperbarui pertanyaan dan seluruh opsi |
| DELETE | `/api/admin/questions` | Admin | Menghapus pertanyaan draft yang belum memiliki riwayat jawaban |

### 2.3 Quiz Attempts

| Method | Endpoint | Role | Fungsi |
|---|---|---|---|
| GET | `/api/quiz-attempts` | Learner | Riwayat percobaan sendiri |
| GET | `/api/quiz-attempts?id=1` | Learner | Detail satu percobaan sendiri |
| POST | `/api/quiz-attempts` | Learner | Memulai percobaan kuis published |
| POST | `/api/quiz-attempts/answer` | Learner | Menyimpan atau mengganti jawaban sebelum submit |
| POST | `/api/quiz-attempts/submit` | Learner | Mengakhiri percobaan dan menghitung nilai |
| POST | `/api/quiz-attempts/abandon` | Learner | Menandai percobaan yang ditinggalkan |

---

## 3. Learning Progress

### 3.1 GET `/api/learning/progress`

Mengambil ringkasan aktivitas akun Learner yang sedang login. Respons memisahkan tiga jenis aktivitas sesuai FR-15.

Contoh bentuk respons:

```json
{
  "success": true,
  "message": "Progres belajar berhasil diambil.",
  "data": {
    "materials": {
      "total": 10,
      "completed": 3,
      "in_progress": 2,
      "not_started": 5,
      "recent": []
    },
    "quizzes": {
      "total_attempts": 4,
      "completed_attempts": 3,
      "average_score": 83.33,
      "recent": []
    },
    "practice": {
      "total_sessions": 5,
      "completed_sessions": 4,
      "total_duration_seconds": 420,
      "recent": []
    }
  }
}
```

Aturan:
- Ringkasan materi hanya menghitung materi dengan `publication_status = published`.
- Materi tanpa baris `user_material_progress` dihitung sebagai `not_started`.
- Percobaan kuis dan sesi praktik selalu difilter berdasarkan `user_id` dari token.
- Riwayat yang terkait materi withdrawn tetap tersimpan di database; riwayat praktik tetap dapat dibaca.
- Endpoint tidak mengembalikan password, token, atau data rahasia akun.

### 3.2 GET `/api/learning/material-progress`

Query opsional: `material_id`.

Aturan:
- Materi published ditampilkan, termasuk yang belum pernah dibuka sebagai `not_started`.
- Riwayat materi withdrawn tetap ditampilkan jika pengguna sudah memiliki catatan progres; materi withdrawn tidak dapat dibuka atau diselesaikan kembali.
- Jika `material_id` diberikan dan tidak ada materi published atau riwayat progres milik pengguna, respons `404`.

### 3.3 POST `/api/learning/material-progress/open`

Request:

```json
{
  "material_id": 1
}
```

Aturan:
- Hanya materi published.
- Status berubah menjadi `in_progress` jika sebelumnya `not_started`.
- `first_opened_at` dicatat satu kali.
- Membuka kembali materi yang sudah `completed` tidak menurunkan statusnya.
- Membuka materi tidak otomatis menyelesaikan materi (BR-04).

### 3.4 POST `/api/learning/material-progress/complete`

Request:

```json
{
  "material_id": 1
}
```

Aturan:
- Hanya materi published.
- Tindakan ini merupakan penandaan selesai yang eksplisit dari Learner.
- `completed_at` dicatat satu kali.
- Status selesai adalah catatan kegiatan, bukan bukti penguasaan materi (BR-05).

---

## 4. Practice Sessions

### 4.1 POST `/api/practice-sessions`

Request:

```json
{
  "material_id": 1,
  "practice_type": "camera"
}
```

Nilai `practice_type`:
- `camera`
- `guided`

Aturan:
- Materi harus published.
- `user_id` diambil dari token.
- `started_at` dibuat oleh database.
- `assessment_status` selalu `not_assessed` pada implementasi ini.
- Frontend tidak boleh mengirim skor, label ketepatan, durasi, atau status penilaian.
- Kamera hanya mencatat kegiatan praktik. Tidak ada rekaman mentah yang dikirim/disimpan dan tidak ada penilaian ketepatan gerakan (BR-06, NFR-04).

### 4.2 POST `/api/practice-sessions/end`

Request:

```json
{
  "session_id": 1
}
```

Aturan:
- Sesi harus dimiliki akun yang sedang login.
- `ended_at` dan `duration_seconds` dihitung oleh server.
- Sesi yang sudah berakhir tidak dapat diakhiri ulang.
- Sesi praktik tetap `not_assessed`.

### 4.3 GET `/api/practice-sessions`

Mengembalikan maksimal 100 sesi terakhir milik Learner. Filter `material_id` bersifat opsional. Riwayat tidak dihapus ketika materi ditarik.

---

## 5. Quiz Management

### 5.1 Aturan Single Choice

Keputusan implementasi Batch 7:
- Setiap pertanyaan memiliki minimal 2 pilihan.
- Setiap pertanyaan wajib memiliki tepat satu pilihan dengan `is_correct = true`.
- Setiap pilihan wajib memiliki teks, gambar, atau keduanya.
- Gambar pertanyaan dan gambar opsi harus berupa media gambar yang dapat diakses Learner.
- `is_correct` hanya dikirim pada endpoint Admin; tidak pernah disertakan dalam soal Learner sebelum percobaan disubmit.
- Pembahasan (`explanation`) hanya dikirim pada detail Admin atau hasil percobaan yang sudah selesai.

### 5.2 POST `/api/admin/quizzes`

Request:

```json
{
  "category_id": 1,
  "title": "Kuis Huruf Hijaiyah",
  "description": "Latihan mengenali huruf hijaiyah."
}
```

Proses:
1. Backend memvalidasi kategori.
2. Backend membuat baris `quizzes`.
3. Backend membuat `quiz_versions` versi 1 dengan status `draft`.
4. Aktivitas Admin dicatat pada `admin_activity_logs`.

### 5.3 PUT `/api/admin/quizzes`

Request mengirim metadata lengkap:

```json
{
  "quiz_id": 1,
  "category_id": 1,
  "title": "Kuis Huruf Hijaiyah Dasar",
  "description": "Deskripsi yang diperbarui."
}
```

Perubahan metadata tidak mengubah isi versi dan jawaban percobaan yang sudah tersimpan.

### 5.4 POST `/api/admin/quiz-versions`

Membuat versi draft baru. Untuk menyalin pertanyaan dan opsi dari versi lama, sertakan `copy_from_version_id`.

```json
{
  "quiz_id": 1,
  "copy_from_version_id": 1
}
```

Jika `copy_from_version_id` tidak dikirim, versi draft dibuat kosong. Nomor versi berikutnya dihitung oleh backend.

### 5.5 POST `/api/admin/questions`

Request:

```json
{
  "quiz_version_id": 1,
  "material_id": 1,
  "media_id": null,
  "question_text": "Manakah isyarat untuk huruf Alif?",
  "explanation": "Alif menggunakan contoh isyarat yang tercantum pada materi.",
  "display_order": 1,
  "options": [
    {
      "option_text": "Pilihan A",
      "media_id": 11,
      "is_correct": true,
      "display_order": 1
    },
    {
      "option_text": "Pilihan B",
      "media_id": 12,
      "is_correct": false,
      "display_order": 2
    }
  ]
}
```

Aturan:
- `quiz_version_id` wajib mengarah ke versi draft.
- `display_order` pertanyaan wajib dan unik dalam satu versi.
- `options` berupa array berisi minimal 2 item.
- Setiap opsi memiliki `is_correct` boolean.
- Tepat satu opsi harus benar.
- Media yang dikirim harus berupa gambar pada materi published saat kuis disusun. Jika materi sumber kemudian ditarik, file gambar tetap dapat diakses selama masih dipakai versi kuis yang published atau pada riwayat percobaan milik Learner tersebut.
- Seluruh pertanyaan dan opsi disimpan dalam satu transaksi.

### 5.6 PUT `/api/admin/questions`

Menggunakan bentuk payload yang sama dengan POST dan menambahkan `question_id`. Seluruh daftar `options` dikirim ulang sebagai pengganti daftar sebelumnya.

Pertanyaan hanya dapat diubah pada versi draft. Pertanyaan yang telah memiliki riwayat jawaban tidak dapat diubah; buat versi kuis baru agar hasil lama tetap konsisten (BR-09).

### 5.7 DELETE `/api/admin/questions`

Request:

```json
{
  "question_id": 1
}
```

Hanya pertanyaan pada versi draft tanpa riwayat jawaban yang dapat dihapus.

### 5.8 POST `/api/admin/quiz-versions/finalize`

Request:

```json
{
  "quiz_version_id": 1
}
```

Penyimpanan final hanya menerima versi kerja internal yang belum tersedia:
- Versi masih berstatus `draft`.
- Memiliki minimal satu pertanyaan.
- Setiap pertanyaan memiliki minimal 2 opsi.
- Setiap pertanyaan memiliki tepat satu opsi benar.
- Setiap opsi berisi teks atau gambar.
- Media gambar dapat diakses Learner.

Saat finalisasi berhasil, versi lain yang sebelumnya `published` untuk kuis yang sama otomatis menjadi `retired`. Semua validasi dan perubahan status berjalan dalam satu transaksi. Riwayat percobaan lama tetap mengarah ke versi lama. Tidak ada endpoint telaah atau publikasi manual yang terpisah.

---

## 6. Quiz Attempts

### 6.1 POST `/api/quiz-attempts`

Request:

```json
{
  "quiz_id": 1
}
```

Aturan:
- Backend memilih versi kuis yang sedang `published`.
- `attempt_number` dihitung backend per pengguna dan per versi.
- `total_questions` dihitung backend.
- Soal dan opsi dikirim tanpa `is_correct` dan tanpa pembahasan.
- Pengguna dapat mengulang kuis; percobaan baru tidak menghapus percobaan lama.

### 6.2 POST `/api/quiz-attempts/answer`

Request:

```json
{
  "attempt_id": 1,
  "question_id": 1,
  "selected_option_id": 11
}
```

Aturan:
- Percobaan harus berstatus `in_progress` dan dimiliki pengguna.
- Pertanyaan harus berasal dari versi yang dipakai percobaan tersebut.
- Opsi harus merupakan opsi dari pertanyaan yang sama.
- Jawaban boleh diganti sebelum submit.
- Backend menyimpan hasil pemeriksaan internal, tetapi tidak mengirim benar/salah ke Learner sebelum submit.

### 6.3 POST `/api/quiz-attempts/submit`

Request:

```json
{
  "attempt_id": 1
}
```

Aturan:
- Backend mengunci percobaan selama perhitungan.
- Soal yang tidak dijawab dihitung salah.
- Nilai dihitung dari kunci di database, bukan dari skor kiriman frontend.
- Rumus: `score = ROUND(correct_answers / total_questions * 100, 2)`.
- Percobaan berubah menjadi `completed` dan `completed_at` dibuat oleh server.
- Hasil dapat menampilkan kunci, jawaban pengguna, dan pembahasan setelah submit.

### 6.4 GET `/api/quiz-attempts`

Mengembalikan maksimal 100 percobaan terakhir milik pengguna yang sedang login.

### 6.5 GET `/api/quiz-attempts?id=1`

Mengembalikan detail percobaan milik pengguna. Percobaan yang masih `in_progress` tidak menampilkan kunci atau pembahasan.

### 6.6 POST `/api/quiz-attempts/abandon`

Request:

```json
{
  "attempt_id": 1
}
```

Hanya percobaan milik pengguna dengan status `in_progress` yang dapat diubah menjadi `abandoned`.

---

## 7. HTTP Status

| Status | Makna |
|---|---|
| 200 | Berhasil mengambil atau memperbarui data |
| 201 | Berhasil membuat data atau memulai percobaan/sesi |
| 400 | Format JSON tidak valid |
| 401 | Autentikasi atau identitas pengguna diperlukan |
| 403 | Role tidak memiliki izin |
| 404 | Data tidak ditemukan atau bukan milik pengguna |
| 409 | Status tidak memungkinkan proses atau percobaan sudah ditutup |
| 413 | Ukuran request terlalu besar |
| 415 | Format request tidak didukung |
| 422 | Validasi data gagal |
| 500 | Kesalahan server yang dicatat pada log server |

---

## 8. Pemetaan Database

| Tabel | Penggunaan |
|---|---|
| `user_material_progress` | Status materi per pengguna |
| `practice_sessions` | Riwayat sesi praktik |
| `quizzes` | Identitas dan metadata kuis |
| `quiz_versions` | Versi dan status publikasi kuis |
| `questions` | Pertanyaan pada versi kuis |
| `question_options` | Pilihan dan kunci jawaban |
| `quiz_attempts` | Percobaan kuis per pengguna dan versi |
| `quiz_attempt_answers` | Jawaban yang dipilih pada percobaan |
| `admin_activity_logs` | Audit tindakan Admin |

**Batch 7 tidak menambah atau mengubah tabel database.** Implementasi menggunakan tabel yang telah tersedia dan diperiksa pada audit database 13 Desember 2026.

---

## 9. Keamanan dan Batasan

- Seluruh query menggunakan PDO prepared statements.
- `user_id`, `admin_id`, skor, nomor percobaan, waktu mulai/selesai, dan durasi ditentukan backend.
- Learner hanya dapat membaca dan mengubah progres, praktik, serta percobaannya sendiri.
- Admin-only endpoints diperiksa melalui RoleMiddleware dan `config/permissions.php`.
- Kunci jawaban tidak dikirim sebelum submit.
- Versi kuis published/retired tidak dapat diubah. Perubahan isi dilakukan pada versi draft baru.
- Riwayat percobaan lama tidak dihapus atau dihitung ulang ketika versi baru diterbitkan.
- Kamera tidak menghasilkan nilai ketepatan karena model pengenalan belum menjadi ruang lingkup versi pameran.
- Tidak ada penyimpanan rekaman mentah kamera pada Batch 7.

Dokumen ini adalah kontrak API dan implementasi Batch 7. Pengujian otomatis harus dijalankan pada database lokal IsyaratQu sebelum fitur dinyatakan lulus integrasi.
