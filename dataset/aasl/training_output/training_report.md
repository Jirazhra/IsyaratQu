# Laporan Training Prototype ArSL 28 Huruf Dasar

> Prototype riset berbasis gambar ArSL. Tidak diintegrasikan ke learner dan tidak mengubah `not_assessed`.

## Dataset dan split

- Sumber lokal: `D:\IsyaratQu\dataset\aasl\RGB ArSL dataset`
- Gambar target: 7055; valid terbaca: 7055; unik setelah deduplikasi: 6873.
- Duplikat persis dikecualikan dari split/training: 182. Berkas sumber tidak dihapus.
- Split seed: `20261217`; rasio nominal 70:15:15; pembagian stratified per kelas. Split berbasis gambar, bukan peraga.
- Identitas peraga dan grup sumber tidak tersedia; hasil tidak membuktikan generalisasi lintas peraga.
- Gambar unik dengan 21 landmark valid: 6381; gagal/ditolak: 492.

| Folder | Label | Gambar sumber | Unik terbaca | Ekstraksi sukses | Gagal |
|---|---|---:|---:|---:|---:|
| Alef | Alif (alif) | 287 | 280 | 261 | 19 |
| Beh | Ba (ba) | 307 | 299 | 278 | 21 |
| Teh | Ta (ta) | 311 | 303 | 280 | 23 |
| Theh | Tsa (tsa) | 305 | 297 | 275 | 22 |
| Jeem | Jim (jim) | 210 | 206 | 189 | 17 |
| Hah | Ha (ḥa) (ha_hah) | 246 | 241 | 190 | 51 |
| Khah | Kha (kha) | 250 | 243 | 198 | 45 |
| Dal | Dal (dal) | 235 | 229 | 214 | 15 |
| Thal | Dzal (dzal) | 202 | 196 | 182 | 14 |
| Reh | Ra (ra) | 227 | 219 | 201 | 18 |
| Zain | Zai (zai) | 201 | 192 | 183 | 9 |
| Seen | Sin (sin) | 266 | 258 | 256 | 2 |
| Sheen | Syin (syin) | 278 | 269 | 267 | 2 |
| Sad | Sad (sad) | 270 | 262 | 258 | 4 |
| Dad | Dad (dad) | 266 | 259 | 252 | 7 |
| Tah | Tha (tha) | 226 | 220 | 199 | 21 |
| Zah | Zha (zha) | 232 | 227 | 209 | 18 |
| Ain | Ain (ain) | 244 | 240 | 214 | 26 |
| Ghain | Ghain (ghain) | 230 | 225 | 218 | 7 |
| Feh | Fa (fa) | 255 | 251 | 238 | 13 |
| Qaf | Qaf (qaf) | 219 | 214 | 198 | 16 |
| Kaf | Kaf (kaf) | 264 | 255 | 249 | 6 |
| Lam | Lam (lam) | 260 | 254 | 248 | 6 |
| Meem | Mim (mim) | 253 | 246 | 236 | 10 |
| Noon | Nun (nun) | 237 | 228 | 210 | 18 |
| Waw | Wau (wau) | 249 | 241 | 205 | 36 |
| Heh | Ha (hā) (ha_heh) | 253 | 252 | 213 | 39 |
| Yeh | Ya (ya) | 272 | 267 | 260 | 7 |

## Model dan evaluasi

- Fitur: 63 koordinat XYZ relatif terhadap wrist dan dinormalisasi dengan jarak MCP 5–17, 15 sudut sendi, serta 3 komponen normal telapak (81 fitur).
- Model: Random Forest ringan; ekspor JSON berisi node pohon dan probabilitas daun agar inferensi dapat direimplementasikan.
- Threshold abstain dipilih hanya dari validation, tepat di atas confidence kesalahan validation tertinggi; nilai `0.912676` (bukan threshold produksi).
- Validation: accuracy `0.9249`, accepted `205/959`, error yang diterima `0`.
- Test image-level: accuracy `0.9330`, macro precision `0.9323`, macro recall `0.9278`, macro F1 `0.9286`.
- Coverage pada threshold validation: `0.2168`; selective accuracy saat diterima: `1.0`.

| Label | Benar / total test | Salah | Precision | Recall | F1 | Mean confidence |
|---|---:|---:|---:|---:|---:|---:|
| alif | 39 / 39 | 0 | 0.9512 | 1.0000 | 0.9750 | 0.9237 |
| ba | 43 / 45 | 2 | 1.0000 | 0.9556 | 0.9773 | 0.6883 |
| ta | 42 / 42 | 0 | 0.9545 | 1.0000 | 0.9767 | 0.9090 |
| tsa | 40 / 41 | 1 | 1.0000 | 0.9756 | 0.9877 | 0.8590 |
| jim | 23 / 28 | 5 | 0.9583 | 0.8214 | 0.8846 | 0.6398 |
| ha_hah | 24 / 29 | 5 | 0.6857 | 0.8276 | 0.7500 | 0.6063 |
| kha | 23 / 29 | 6 | 0.8214 | 0.7931 | 0.8070 | 0.6728 |
| dal | 26 / 31 | 5 | 0.9286 | 0.8387 | 0.8814 | 0.5601 |
| dzal | 22 / 27 | 5 | 0.7857 | 0.8148 | 0.8000 | 0.5724 |
| ra | 31 / 33 | 2 | 0.8857 | 0.9394 | 0.9118 | 0.6252 |
| zai | 22 / 27 | 5 | 0.9565 | 0.8148 | 0.8800 | 0.5846 |
| sin | 38 / 38 | 0 | 0.8444 | 1.0000 | 0.9157 | 0.7901 |
| syin | 39 / 40 | 1 | 1.0000 | 0.9750 | 0.9873 | 0.8206 |
| sad | 35 / 39 | 4 | 0.8750 | 0.8974 | 0.8861 | 0.6656 |
| dad | 34 / 36 | 2 | 0.9714 | 0.9444 | 0.9577 | 0.7402 |
| tha | 25 / 28 | 3 | 0.9259 | 0.8929 | 0.9091 | 0.4923 |
| zha | 29 / 31 | 2 | 0.9667 | 0.9355 | 0.9508 | 0.5998 |
| ain | 30 / 30 | 0 | 0.9375 | 1.0000 | 0.9677 | 0.7634 |
| ghain | 32 / 33 | 1 | 1.0000 | 0.9697 | 0.9846 | 0.7801 |
| fa | 34 / 37 | 3 | 0.8718 | 0.9189 | 0.8947 | 0.5951 |
| qaf | 29 / 31 | 2 | 0.9667 | 0.9355 | 0.9508 | 0.6029 |
| kaf | 31 / 37 | 6 | 0.9688 | 0.8378 | 0.8986 | 0.7958 |
| lam | 38 / 38 | 0 | 1.0000 | 1.0000 | 1.0000 | 0.7619 |
| mim | 34 / 35 | 1 | 1.0000 | 0.9714 | 0.9855 | 0.7762 |
| nun | 30 / 30 | 0 | 1.0000 | 1.0000 | 1.0000 | 0.6454 |
| wau | 29 / 29 | 0 | 0.9355 | 1.0000 | 0.9667 | 0.9502 |
| ha_heh | 32 / 33 | 1 | 0.9143 | 0.9697 | 0.9412 | 0.6780 |
| ya | 37 / 39 | 2 | 1.0000 | 0.9487 | 0.9737 | 0.8030 |

Confusion matrix test, baris aktual dan kolom prediksi mengikuti urutan label pada model JSON:

```text
[39, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 43, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0]
[0, 0, 42, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 40, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 23, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 24, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 6, 23, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 1, 0, 0, 26, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0]
[0, 0, 1, 0, 0, 0, 0, 1, 22, 1, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 1, 0, 31, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 1, 0, 0, 0, 0, 0, 4, 0, 22, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 38, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 39, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 35, 1, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 34, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 25, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 29, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 30, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 32, 0, 0, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 34, 1, 0, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 29, 0, 0, 0, 0, 0, 1, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 31, 0, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 38, 0, 0, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 34, 0, 0, 1, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 30, 0, 0, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 29, 0, 0]
[1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 32, 0]
[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 37]
```

- Metrik ini hanya evaluasi stratified image-level. Tidak membuktikan kesesuaian pedagogis Kitabah atau generalisasi pada peserta baru.
- Keluaran kamera hanya prototipe eksperimental. Tidak membuktikan kesetaraan pedagogis Kitabah atau generalisasi peraga; backend tetap `not_assessed`.

## Integritas sumber, gerakan, dan lisensi

- Pemeriksaan visual lokal menunjukkan konfigurasi jari secara umum serupa dengan ilustrasi huruf aplikasi. Namun orientasi telapak dan kesetaraan pedagogis ArSL dengan isyarat Kitabah belum diverifikasi oleh penelaah Kitabah; pemetaan label belum dianggap tersahkan.
- Jumlah folder lokal `Teh` adalah 311, sedangkan tabel distribusi pada publikasi yang ditemukan mencantumkan 226. Meskipun total lokal 31 folder berjumlah 7.856, perbedaan kelas ini menandakan versi/manifest paket perlu dikonfirmasi.
- Folder lokal tidak menyertakan lisensi atau manifest provenance. Kartu mirror AASL mencantumkan CC BY-SA 4.0, sementara salinan naskah yang ditemukan mencatat CC BY-NC-SA 4.0. Lisensi paket lokal perlu dikonfirmasi sebelum model/data turunan didistribusikan.
- Atribusi yang ditemukan: Muhammad Al-Barham, Adham Alsharkawi, Musa Al-Yaman, Mohammad Al-Fetyani, Ashraf Elnagar, Ahmad Abu SaAleek, Mohammad Al-Odat, ‘RGB Arabic Alphabets Sign Language Dataset’ (2023), arXiv:2301.11932; dataset tersedia melalui Kaggle menurut naskah.
- Sumber provenance/lisensi yang dibandingkan: https://arxiv.org/abs/2301.11932, https://huggingface.co/datasets/pain/AASL, dan https://www.researchgate.net/publication/367558339_RGB_Arabic_Alphabets_Sign_Language_Dataset.

## Berkas keluaran

- `dataset_manifest.csv`, `split_manifest.csv`, `landmark_features.csv`
- `classification_report.json`, `confusion_matrix.png`, `model_random_forest.json`, `preprocessing_config.json`
- `train_classifier.py` untuk mereproduksi seluruh proses dalam virtual environment `.venv`.
