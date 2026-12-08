# Backend Pilara

REST API berbasis Dart dan Shelf dengan Cloud Firestore sebagai penyimpanan.

## Menjalankan server

Aktifkan Cloud Firestore pada project Firebase serta siapkan kredensial Firebase
Admin. Foto avatar disimpan di dokumen pengguna; sampul tantangan disimpan pada
subdokumen `weekly_challenges/{challengeId}/covers/current`, terpisah dari
dokumen tantangan. Tiap gambar dibatasi 512 KB agar dokumennya tetap di bawah
batas Firestore sebesar 1 MiB.
Untuk development lokal, unduh service account JSON dari Firebase
Console, simpan di luar repository, lalu atur Application Default Credentials
melalui environment variable. Jangan commit file kredensial atau JWT secret.

Pada Windows, salin `.env.example` menjadi `.env`, lalu isi project ID, path
service account di luar repository, dan `JWT_SECRET` acak minimal 32 karakter.
File `.env` tidak dimuat otomatis oleh Dart; gunakan script ini agar nilainya
diteruskan ke proses backend tanpa mencetak secret:

```powershell
Copy-Item .env.example .env
# Edit .env dan isi nilai lokal yang benar.
.\scripts\run_local.ps1
```

Server harus tetap berjalan di terminal tersebut. Verifikasi API dan koneksi
Firestore dari terminal lain:

```powershell
Invoke-RestMethod http://127.0.0.1:8080/api/health
```

Respons sukses adalah `{"status":"ok"}`. Server tidak akan memberikan respons
sukses jika Firestore tidak dapat diakses.

```powershell
$env:FIREBASE_PROJECT_ID = "ID_PROJECT_FIREBASE"
$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\path\di-luar-repository\service-account.json"
$secretBytes = New-Object byte[] 32
[Security.Cryptography.RandomNumberGenerator]::Fill($secretBytes)
$env:JWT_SECRET = '<replace-with-a-random-secret-of-at-least-32-characters>'
dart pub get
dart run bin/server.dart
```

Server mendengarkan pada port `8080` secara default; atur `PORT` untuk port
lain. Dokumen contoh artikel dan titik pilah dibuat saat pertama server mulai
dan tidak menimpa dokumen yang sudah ada. Akun disimpan dengan hash bcrypt;
token bearer berlaku selama 12 jam. Untuk deployment di Google Cloud, gunakan
Application Default Credentials dari service account runtime dan hindari
service account key file.

Untuk Flutter Windows/web, URL default API adalah `http://127.0.0.1:8080`.
Android emulator perlu alamat host berikut:

```powershell
flutter run --dart-define=PILARA_API_URL=http://10.0.2.2:8080
```

HTTP diizinkan hanya untuk build debug Android; deployment harus memakai HTTPS.
Perangkat fisik perlu URL/IP server yang dapat dijangkau dari jaringan
perangkat. Untuk Flutter web production, set `CORS_ALLOWED_ORIGINS` ke daftar
origin yang diizinkan, dipisahkan koma. Tanpa konfigurasi itu, CORS hanya
menerima origin loopback HTTP untuk development. CORS mengizinkan preflight
`PATCH` untuk pembaruan profil.

## Endpoint

Semua respons menggunakan JSON.

| Method | Path | Auth | Keterangan |
| --- | --- | --- | --- |
| `GET` | `/api/health` | Tidak | Memeriksa server dan koneksi Firestore |
| `POST` | `/api/auth/register` | Tidak | Buat akun dan terima token |
| `POST` | `/api/auth/login` | Tidak | Masuk dan terima token |
| `POST` | `/api/auth/google` | Tidak | Verifikasi Firebase ID token Google dan terima token Pilara |
| `GET` | `/api/auth/me` | Bearer | Profil akun aktif |
| `PATCH` | `/api/auth/me` | Bearer | Perbarui nama dan bio akun aktif |
| `POST` | `/api/me/avatar` | Bearer | Validasi dan simpan avatar JPEG kecil di Firestore |
| `GET` | `/api/articles` | Tidak | Metadata katalog artikel |
| `GET` | `/api/waste-points` | Tidak | Daftar titik pilah, kategori, kota, jam operasional, hari tutup, dan telepon |
| `GET` | `/api/me/activities?month=YYYY-MM&timezoneOffsetMinutes=420` | Bearer | Riwayat dan ringkasan poin, berat setoran, estimasi CO₂e, dan streak |
| `POST` | `/api/me/activities` | Bearer | Simpan hasil scan baru; setiap klasifikasi tersimpan memberi 1 poin |
| `POST` | `/api/me/deposits` | Bearer | Catat setoran mandiri berisi material dan berat; satu catatan memberi 10 poin |
| `GET` | `/api/me/tutorial-progress` | Bearer | Ambil progres tutorial akun aktif |
| `PUT` | `/api/me/tutorial-progress/{tutorialId}` | Bearer | Simpan langkah; penyelesaian penuh memberi 10 poin satu kali |
| `DELETE` | `/api/me/tutorial-progress/{tutorialId}` | Bearer | Hapus progres tutorial |
| `GET` | `/api/me/weekly-challenge` | Bearer | Tantangan aktif atau terjadwal berikutnya dan progres partisipasi |
| `POST` | `/api/me/weekly-challenges/{challengeId}/join` | Bearer | Ikuti tantangan yang sedang berlangsung |
| `GET` | `/api/me/weekly-challenges/history` | Bearer | Riwayat dan hasil akhir tantangan yang diikuti |
| `GET` | `/api/admin/weekly-challenges` | Bearer admin | Daftar draf, terbit, kedaluwarsa, dan dibatalkan |
| `POST` | `/api/admin/weekly-challenges` | Bearer admin | Buat draf tantangan |
| `PUT` | `/api/admin/weekly-challenges/{challengeId}/draft` | Bearer admin | Ubah seluruh konfigurasi draf |
| `DELETE` | `/api/admin/weekly-challenges/{challengeId}` | Bearer admin | Hapus draf saja |
| `POST` | `/api/admin/weekly-challenges/{challengeId}/publish` | Bearer admin | Terbitkan tantangan jika jadwalnya belum dipakai |
| `PATCH` | `/api/admin/weekly-challenges/{challengeId}/details` | Bearer admin | Koreksi judul dan petunjuk tantangan terbit |
| `POST` | `/api/admin/weekly-challenges/{challengeId}/cancel` | Bearer admin | Batalkan tantangan terbit tanpa menghapus riwayat |
| `POST` | `/api/admin/weekly-challenges/{challengeId}/cover` | Bearer admin | Simpan atau ganti sampul JPEG tantangan di Firestore (maks. 512 KB) |
| `GET` | `/api/me/events` | Bearer | Daftar acara terpublikasi yang belum dimulai dan status pendaftaran akun |
| `POST` | `/api/me/events/{eventId}/registration` | Bearer | Daftar ke acara jika kapasitas masih tersedia |
| `DELETE` | `/api/me/events/{eventId}/registration` | Bearer | Batalkan pendaftaran acara |
| `GET` | `/api/me/agenda` | Bearer | Daftar jadwal milik akun aktif |
| `POST` | `/api/me/agenda` | Bearer | Buat jadwal pribadi |
| `PUT` | `/api/me/agenda/{agendaItemId}` | Bearer | Perbarui jadwal milik akun aktif |
| `DELETE` | `/api/me/agenda/{agendaItemId}` | Bearer | Hapus jadwal milik akun aktif |

Contoh registrasi:

```json
{"name":"Nama Pengguna","email":"user@example.com","password":"minimal-8-karakter"}
```

Login Google menerima Firebase ID token dari aplikasi Flutter:

```json
{"idToken":"<firebase-id-token>"}
```

Server memverifikasi token, provider Google, dan email terverifikasi melalui
Firebase Admin sebelum menerbitkan JWT Pilara. Akun dengan email yang sudah
terdaftar akan digunakan kembali; akun Google baru dibuat tanpa password.
Kredensial Firebase Admin harus mengarah ke project yang sama dengan aplikasi
Firebase Flutter dan hanya disimpan di lingkungan server.

Perbarui nama dan bio profil (bio boleh kosong):

```json
{"name":"Nama Baru","bio":"Suka memilah sampah."}
```

Nama wajib berisi 1–80 karakter dan bio maksimal 280 karakter. Email akun tidak
dapat diubah melalui endpoint ini.

Unggah avatar menggunakan body JSON berikut; ukuran gambar maksimum 512 KB:

```json
{"imageBase64":"<base64-jpeg>","contentType":"image/jpeg"}
```

Server menyimpan gambar JPEG sebagai data URL pada dokumen pengguna di
Firestore. Endpoint hanya menerima JPEG valid dengan token bearer akun aktif.
Batas ukuran menjaga dokumen tetap di bawah batas Firestore 1 MiB.

Contoh menyimpan hasil klasifikasi:

```json
{"wasteType":"Organik"}
```

Hasil klasifikasi baru disimpan dengan kategori `Dipilah` dan **1 poin**.
Aktivitas lama tidak dihitung ulang. Nilai `confidence` opsional untuk
klasifikasi AI yang tidak menyediakan skor keyakinan terkalibrasi.
Catatan setoran memakai `POST /api/me/deposits` dengan body berikut:

```json
{"materials":[{"material":"paper","weightKg":1.5},{"material":"glass","weightKg":2}]}
```

Material yang diterima: `paper`, `mixedPlastic`, `aluminumCan`, `steelCan`,
`glass`, dan `foodWaste`. Setiap catatan harus memuat 1–6 material berbeda;
berat tiap material harus lebih dari 0 dan maksimal 10.000 kg. Server menghitung
berat total, estimasi CO₂e berbasis faktor EPA WARM, serta memberi 10 poin satu
kali untuk satu catatan—bukan untuk setiap material. Laporan bersifat mandiri
dan tidak diverifikasi. Streak menghitung hari lokal berurutan yang memiliki
setidaknya satu setoran; beberapa setoran dalam hari yang sama tetap satu hari.
`GET /api/me/activities` menerima `timezoneOffsetMinutes` (−840 sampai 840)
untuk menghitung streak sesuai zona waktu perangkat dan, bila `month` digunakan,
menentukan batas bulan lokal.
Progres tutorial hanya disimpan untuk akun yang sedang masuk. `completedSteps`
harus berada dalam rentang jumlah langkah materi yang dikenal; menyimpan nilai 0
menandai tutorial sudah dimulai. Pelaporan semua langkah memberi 10 poin satu
kali per materi dan aktivitasnya muncul di riwayat. Menghapus progres dengan
`DELETE` tidak menarik kembali poin yang sudah diterima dan tidak mengizinkan
reward yang sama diberikan ulang.
Tantangan mingguan berlangsung Senin 00.00 WIB hingga Senin berikutnya pukul
00.00 WIB. Operator membuat draf lewat endpoint admin dengan tanggal mulai
format `YYYY-MM-DD` yang harus jatuh pada hari Senin, lalu menerbitkannya.
Tantangan untuk minggu yang sedang berjalan boleh diterbitkan selama periodenya
belum berakhir; tantangan untuk pekan yang sudah lewat ditolak. Jadwal terbit
yang bertumpang tindih juga ditolak, sedangkan tantangan lama tetap disimpan
untuk arsip. Pengguna harus menekan Ikuti saat tantangan sedang berlangsung
agar hanya aktivitas setelah waktu bergabung yang dihitung. Objektif yang
tersedia adalah jumlah scan berhasil (`scan_count`) atau kategori sampah unik
(`unique_waste_types`). Penyelesaian memberi 25 poin satu kali dan dicatat pada
riwayat aktivitas. Catatan aktivitas adalah bukti penggunaan aplikasi, bukan
verifikasi independen terhadap kegiatan fisik. Draf dapat diubah atau dihapus.
Setelah diterbitkan, hanya judul dan petunjuk yang dapat dikoreksi; target,
objektif, dan jadwal tetap. Tantangan terbit yang belum berakhir dapat
dibatalkan: pendaftaran dan progres berikutnya berhenti, sementara dokumen,
riwayat partisipasi, dan poin yang sudah diberikan tetap disimpan. Tantangan
terbit, kedaluwarsa, atau dibatalkan tidak dapat dihapus melalui API.
Sampul JPEG maksimal 512 KB dapat dipilih dari galeri saat membuat atau mengedit
draf, atau ditambahkan/diganti pada tantangan terbit yang belum berakhir.
Backend menyimpan gambar sebagai data URL pada subdokumen
`weekly_challenges/{challengeId}/covers/current` di Firestore, terpisah dari
dokumen utama tantangan; sampul ditampilkan pada beranda dan halaman tantangan.
Data gambar menambah pemakaian kuota penyimpanan dan transfer Firestore.

Akses admin ditentukan server-side dari `users/{id}.role == "admin"`. Untuk
menjadikan akun operator, ubah field `role` pada dokumen akun yang tepat melalui
konsol Firebase atau lingkungan tepercaya yang memakai Firebase Admin SDK.
Jangan menyediakan perubahan role melalui klien atau API profil; batasi juga
aturan Firestore agar aplikasi klien tidak dapat mengubah field `role`.
Acara tidak dibuat dengan data seed. Operator mengelola dokumen terpublikasi pada
koleksi Firestore `events`; API hanya menampilkan acara mendatang. Pendaftaran
disimpan per akun, bersifat idempotent, dan transaksi Firestore memperbarui
`participantCount` secara konsisten serta menolak pendaftaran ketika kapasitas
penuh. `POST` mengembalikan `409 event_unavailable` jika acara sudah dimulai,
tidak terpublikasi, atau penuh.
Agenda tersimpan per akun pada `users/{id}/agenda`. Judul wajib 1–100 karakter,
deskripsi maksimal 500 karakter, `startsAt` harus berupa waktu ISO 8601 dengan
zona waktu, dan `reminderMinutesBefore` opsional bernilai `null` atau 0–10080.
Backend menyinkronkan data jadwal saja; pengingat dijadwalkan sebagai notifikasi
lokal di perangkat pengguna dan tidak dikirim oleh server.
Titik pilah yang di-seed saat pertama berjalan masih data contoh dari UI dan
koordinat serta jam operasionalnya harus diverifikasi sebelum dipakai sebagai
lokasi nyata. `closedDays` memakai nomor hari `DateTime.weekday` (1 = Senin,
7 = Minggu). `accepts` berisi material yang diterima; `acceptedWaste` tetap
berisi kategori dan `openTime` tetap tersedia agar klien lama tetap kompatibel.
API artikel menyediakan metadata; konten lengkap artikel masih disimpan di
aplikasi Flutter.

### Struktur Firestore

- `users/{id}` menyimpan akun dan hash password.
- `_user_emails/{encodedEmail}` mengindeks email unik ke ID akun.
- `users/{id}/activities/{activityId}` menyimpan riwayat scan, belajar, dan
  setoran akun. Dokumen setoran juga menyimpan daftar material, berat total,
  serta estimasi CO₂e.
- `users/{id}/tutorial_progress/{tutorialId}` menyimpan progres tutorial akun.
- `users/{id}/weekly_challenge_participation/{challengeId}` menyimpan waktu ikut,
  progres, status selesai, dan satu kali hadiah poin.
- `users/{id}/event_registrations/{eventId}` menyimpan pendaftaran acara.
- `users/{id}/agenda/{agendaItemId}` menyimpan jadwal pribadi akun.
- `events/{eventId}` menyimpan data acara yang dikelola operator:
  `published` (`true` untuk ditampilkan), `title`, `location`, `type`
  (`cleanup`, `workshop`, atau `bank`), dan `startsAt` (Timestamp) wajib;
  dokumen tanpa `published: true` tidak ditampilkan. `description`, `coverImage`,
  `participantCount` (integer, default 0), dan `capacity` (integer positif atau
  null/tidak ada untuk tanpa batas) opsional.
- `weekly_challenges/{challengeId}` menyimpan tantangan yang dikelola operator:
  judul, petunjuk, objektif, target, `startsAt`, `endsAt`, status, serta hadiah.
  Tantangan yang dibatalkan berstatus `cancelled` dan mencatat `cancelledAt`;
  dokumennya dipertahankan agar riwayat peserta tetap dapat dibaca.
- `weekly_challenges/{challengeId}/covers/current` menyimpan sampul JPEG
  opsional sebagai data URL di dokumen terpisah; ukuran file maksimal 512 KB.
- `_locks/weekly_challenge_publish` menserialisasi publikasi agar dua operator
  tidak menerbitkan jadwal yang bertumpang tindih secara bersamaan.
- `articles/{id}` dan `waste_points/{id}` menyimpan katalog.
- `_counters/{name}` mengalokasikan ID numerik agar kompatibel dengan Flutter.

Server menggunakan Firebase Admin SDK dan melewati Firestore Security Rules.
Jangan pernah memberikan kredensial service account kepada aplikasi Flutter.
Flutter tetap terhubung ke REST API yang sama; aplikasi tidak perlu mengakses
Firestore secara langsung. Data lama dari PostgreSQL tidak dipindahkan otomatis
dan perlu dimigrasikan terpisah bila harus dipertahankan.

Autentikasi memakai header:

```text
Authorization: Bearer <token>
```

## Validasi

```powershell
dart test
dart analyze
```

Test endpoint menggunakan repository in-memory. Untuk memverifikasi integrasi
Firestore, atur kredensial dan project ID seperti di atas, jalankan server, lalu
periksa `GET /api/health`.
