# Pilara

## Firebase AI dan Google Sign-In

Pilala memakai Firebase AI Logic untuk chat dan identifikasi foto. Login Google
mengambil Firebase ID token, lalu menukarkannya ke backend Pilara untuk sesi API.
Android memakai konfigurasi Firebase lokal di `android/app/google-services.json`;
file konfigurasi itu diabaikan Git dan tidak boleh dikirim sebagai pengganti
kredensial server.

Gunakan project Firebase yang sama pada aplikasi dan backend. Aktifkan Google
sebagai provider di Firebase Authentication, Firebase AI Logic untuk model yang
dipakai, serta daftarkan SHA aplikasi Android untuk Google Sign-In. Pada build
debug, daftarkan token Firebase App Check debug sesuai petunjuk log perangkat.

Backend perlu menerima `FIREBASE_PROJECT_ID`, `GOOGLE_APPLICATION_CREDENTIALS`,
dan `JWT_SECRET` melalui environment runtime. Jangan masukkan kredensial Admin
atau secret ke aplikasi Flutter. Konfigurasi `GoogleService-Info.plist` dan URL
scheme OAuth untuk iOS/macOS belum tersedia di worktree ini; platform tersebut
memerlukan konfigurasi Firebase tersendiri.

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
