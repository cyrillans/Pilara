# Pilara

## Firebase AI dan Google Sign-In

Pilala memakai Firebase AI Logic dengan model `gemini-3.5-flash-lite` untuk chat
dan identifikasi foto. Login Google mengambil Firebase ID token, lalu
menukarkannya ke backend Pilara untuk sesi API.
Android memakai konfigurasi Firebase lokal di `android/app/google-services.json`;
file konfigurasi itu diabaikan Git dan tidak boleh dikirim sebagai pengganti
kredensial server.

Kamera utama dan foto yang dikirim ke Pilara Bot memakai layanan Gemini yang
sama. Gambar kamera diputar sesuai orientasi, diperkecil maksimal 1024 piksel,
dan dikirim sebagai JPEG. Riwayat tidak menyimpan skor confidence karena Gemini
tidak memberikan skor tersebut pada respons klasifikasi ini.

Gunakan project Firebase yang sama pada aplikasi dan backend. Aktifkan Google
sebagai provider di Firebase Authentication, Firebase AI Logic untuk model yang
dipakai, serta daftarkan SHA aplikasi Android untuk Google Sign-In. Pada build
debug, daftarkan token Firebase App Check debug sesuai petunjuk log perangkat.

Backend perlu menerima `FIREBASE_PROJECT_ID`, `GOOGLE_APPLICATION_CREDENTIALS`,
dan `JWT_SECRET` melalui environment runtime. Jangan masukkan kredensial Admin
atau secret ke aplikasi Flutter. Konfigurasi `GoogleService-Info.plist` dan URL
scheme OAuth untuk iOS/macOS belum tersedia di worktree ini; platform tersebut
memerlukan konfigurasi Firebase tersendiri.

## Poin dan level

Scan AI baru yang berhasil memberi 1 poin. Menyelesaikan seluruh langkah sebuah
materi belajar memberi 10 poin satu kali per materi. Level 1 dimulai pada 100
poin dan setiap level berikutnya membutuhkan 100 poin tambahan tanpa batas
maksimum. Poin scan dan tutorial pada aktivitas lama tidak dihitung ulang.
Hanya setoran mandiri pertama pada setiap hari kalender lokal yang memberi 10
poin; riwayat setoran diselaraskan dengan aturan ini. Poin tantangan mingguan
direncanakan sebesar 25 setelah penyelesaian dapat diverifikasi oleh backend.
Berat wajib dicatat untuk setiap material. Streak dihitung dari hari kalender
lokal dengan setidaknya satu setoran.
Beranda menampilkan jumlah setoran, total berat, dan estimasi CO₂e yang
dihindari. Estimasi memakai faktor EPA WARM yang membandingkan daur ulang atau
pengomposan dengan rata-rata penimbunan sampah di AS; bukan emisi langsung dari
setoran atau pengukuran dampak lokal. Setoran dilaporkan sendiri dan tidak
diverifikasi.

Sakelar notifikasi di Profil mengatur pengingat agenda lokal pada perangkat.
Izin notifikasi sistem diperlukan untuk mengaktifkan atau menjadwalkan pengingat.
Menu Email & Akun menampilkan email login yang terdaftar dan menyediakan aksi
salin; perubahan alamat email atau kata sandi belum didukung.

## Menjalankan lokal

1. Siapkan backend sesuai `backendPilara/README.md` dan pastikan
   `GET http://127.0.0.1:8080/api/health` mengembalikan `{"status":"ok"}`.
2. Jalankan `flutter pub get`.
3. Android emulator dapat memakai URL default `http://10.0.2.2:8080`. Untuk
   menjalankan secara eksplisit:

   ```powershell
   flutter run --dart-define=PILARA_API_URL=http://10.0.2.2:8080
   ```

4. Ponsel fisik melalui USB: jalankan `adb reverse tcp:8080 tcp:8080`, lalu:

   ```powershell
   flutter run --dart-define=PILARA_API_URL=http://127.0.0.1:8080
   ```

   Tanpa USB reverse, gunakan alamat IP komputer yang dapat dijangkau dari
   ponsel dan pastikan firewall mengizinkan port backend.

## Build untuk deployment

Build release wajib menerima URL backend HTTPS; aplikasi sengaja menolak URL
HTTP atau URL lokal pada mode release agar konfigurasi development tidak ikut
terkirim ke pengguna:

```powershell
flutter build appbundle --release `
  --dart-define=PILARA_API_URL=https://API-ANDA
```

Jangan menyimpan service account Firebase Admin atau `JWT_SECRET` di aplikasi.
Pasang keduanya sebagai konfigurasi/secret pada runtime backend. Pastikan
backend dan `google-services.json` menggunakan project Firebase yang sama,
Google Sign-In sudah mendaftarkan SHA release, serta Firebase AI Logic dan
App Check sudah dikonfigurasi untuk aplikasi yang dirilis.
