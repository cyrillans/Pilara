# Pilara

Pilara adalah aplikasi berbasis Flutter yang membantu masyarakat dalam memilah sampah secara lebih mudah, cepat, dan edukatif. Aplikasi ini menggabungkan fitur klasifikasi sampah berbasis kamera dengan informasi edukasi agar pengguna lebih sadar terhadap pentingnya pengelolaan sampah yang benar.

## Daftar Isi

- [Tentang Aplikasi](#tentang-aplikasi)
- [Fitur Utama](#fitur-utama)
- [Teknologi](#teknologi)
- [Kategori Sampah](#kategori-sampah)
- [Machine Learning](#machine-learning)
- [Tampilan Aplikasi](#tampilan-aplikasi)"
- [Struktur Folder](#struktur-folder)
- [Instalasi](#instalasi)
- [Status Pengembangan](#status-pengembangan)
- [Tim Pengembang](#tim-pengembang)

## Tentang Aplikasi

Pilara hadir sebagai solusi digital untuk mendukung pengelolaan sampah rumah tangga dan lingkungan. Latar belakang aplikasi ini berangkat dari kebutuhan masyarakat untuk mengenali jenis sampah dengan lebih mudah, sekaligus mendorong kebiasaan memilah sampah sejak dini.

Tujuan utama Pilara adalah:

- mempermudah pengguna dalam mengidentifikasi jenis sampah,
- membantu pengelolaan sampah berdasarkan kategori yang benar,
- memberikan edukasi melalui artikel dan informasi lingkungan,
- meningkatkan kesadaran serta partisipasi masyarakat dalam pengelolaan sampah.

## Fitur Utama

Aplikasi Pilara memiliki beberapa fitur utama, yaitu:

- Home
- Pilah Sampah
- Kamera (identifikasi foto dengan Gemini)
- Riwayat
- Profile
- Artikel
- Pilara Bot (chat asisten kebersihan dan identifikasi sampah dari foto)

Penjelasan singkat:

- Home: menampilkan ringkasan fitur dan navigasi utama aplikasi.
- Pilah Sampah: fitur utama untuk mengelompokkan sampah berdasarkan kategori.
- Kamera: mengambil foto sampah untuk klasifikasi menggunakan Firebase AI Logic.
- Riwayat: menampilkan aktivitas atau data sampah yang sebelumnya diproses.
- Profile: menampung data pengguna dan pengaturan akun.
- Artikel: menyediakan edukasi terkait sampah, lingkungan, dan pengelolaan limbah.
- Pilara Bot: menjawab pertanyaan seputar kebersihan dan mengidentifikasi sampah dari foto.

## Teknologi

Project ini dibangun menggunakan teknologi berikut:

- Flutter
- Dart
- Camera
- Firebase AI Logic (`firebase_ai`)
- Geolocator
- Flutter Map
- Maps Launcher
- URL Launcher
- Firebase App Check dan `image_picker`

Kamera dan identifikasi foto di Pilara Bot memakai layanan Gemini yang sama.
File model TFLite lama masih tersimpan sebagai aset, tetapi tidak digunakan oleh
alur klasifikasi saat ini.

Profil mendukung perubahan nama dan bio melalui backend, sedangkan email tetap
menjadi informasi login. Preferensi tampilan terang/gelap disimpan pada
perangkat dan diterapkan ke tema aplikasi.

## Kategori Sampah

Aplikasi Pilara mengelompokkan sampah ke dalam beberapa kategori utama, yaitu:

- Anorganik
- B3
- Organik
- Lainnya

Kategori ini digunakan untuk membantu proses klasifikasi dan edukasi mengenai jenis sampah yang berbeda serta cara penanganannya.

## Identifikasi Sampah

Kamera utama dan unggah foto di chat Pilara Bot memakai Firebase AI Logic dengan
model `gemini-2.5-flash`. Hasil berisi nama benda, kategori, dan cara
pengolahan; hasil kamera disimpan ke riwayat dengan +1 score perscan.


## Tampilan Aplikasi

Berikut adalah area tampilan utama yang terdapat pada aplikasi Pilara:

- Home Screen
- Pilah Sampah Screen
- Kamera / Scan Sampah Screen
- Riwayat Screen
- Profile Screen
- Artikel Screen
- Kalkulator perhitungan estimasi CO2
- kalkulator operasi hitung dasar
- weekly challenge


## Struktur Folder Pilara

Berikut struktur folder penting dalam project Pilara:

```text
pilara/
├─ android/              # Konfigurasi project Android
├─ ios/                  # Konfigurasi project iOS
├─ linux/                # Konfigurasi project Linux
├─ macos/                # Konfigurasi project macOS
├─ windows/              # Konfigurasi project Windows
├─ web/                  # Konfigurasi project web
├─ assets/
│  ├─ images/           # Gambar/logo/UI assets
│  └─ models/
│     ├─ model.tflite   # Model TensorFlow Lite
│     └─ labels.txt     # Label kelas model
├─ lib/
│  ├─ data/             # Data dummy dan data aplikasi
│  ├─ routers/          # Routing aplikasi
│  ├─ screens/          # Halaman utama aplikasi
│  ├─ services/         # Logika layanan dan integrasi
│  └─ main.dart         # Entry point aplikasi
├─ test/                 # Uji otomatis
├─ analysis_options.yaml
├─ pubspec.yaml          # Konfigurasi dependency Flutter
├─ README.md            # Dokumentasi project
└─ ...
```

## Instalasi

Untuk menjalankan project Pilara di komputer, ikuti langkah berikut:

1. Pastikan Flutter dan Dart sudah terpasang di komputer Anda.
2. Clone repository project ini.
3. Masuk ke folder project:

```bash
cd Pilara
```

4. Instal dependency project:

```bash
flutter pub get
```

5. Jalankan aplikasi:

```bash
flutter run
```

## Status Pengembangan

Status pengembangan proyek Pilara saat ini:

### Sudah dikembangkan

- Splash screen
- Sign in / sign up
- Home
- Kamera
- Pilah Sampah
- Riwayat
- Profile
- Artikel
- Pilara Bot (chat kebersihan dan identifikasi sampah dari foto)
- Integrasi model TFLite

### Masih dalam pengembangan

- Optimasi akurasi model klasifikasi sampah
- Peningkatan desain UI/UX
- Penambahan data riwayat yang lebih lengkap
- Penyempurnaan fitur edukasi dan analitik penggunaan
- Pengujian lintas perangkat dan perbaikan bug
- uji coba fitur komunitas

## Tim Pengembang

Pilara dikembangkan oleh tim yang terdiri dari:

- Cyrilla Nathania Silalahi 241401067
- Muhammad Adli Humaidi 241401103
- Resti Nadia Marpaung 241401139

# Berikut link drive menuju aplikasi yang telah kami bangun
https://drive.google.com/drive/folders/1qOt0WX0EotB77l4XM2IAFSrMfKQWwEVj
Pilara adalah proyek yang menggabungkan teknologi mobile modern dengan kecerdasan buatan untuk mendorong perubahan perilaku masyarakat dalam membuang dan memilah sampah dengan lebih bijak.
 #
