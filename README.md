# StudyFlow

**StudyFlow** adalah aplikasi mobile manajemen belajar berbasis **Flutter** dan **Firebase** yang dirancang untuk membantu pelajar dan mahasiswa mengatur jadwal kuliah/belajar, mengelola daftar tugas, mencatat rangkuman materi, menjaga fokus dengan timer belajar, serta memantau progres belajar mingguan.

Antarmuka aplikasi menggunakan tema **Calm Focus** (*Sage Green & Warm Neutral*) yang nyaman dipandang untuk sesi belajar harian.

---

## Fitur Utama

- **Autentikasi Pengguna (`auth`)**
  - Registrasi dan login menggunakan email dan kata sandi melalui Firebase Authentication.
  - Pengalihan otomatis antara halaman login dan beranda melalui `AuthGate`.
- **Beranda (`home`)**
  - Ringkasan jadwal hari ini dan daftar tugas yang belum selesai (hingga 3 tugas terdekat) lengkap dengan tombol tandai selesai beserta aksi *Batal*.
  - Tombol tambah tugas cepat dan dukungan *pull-to-refresh*.
  - Kartu kutipan motivasi harian dari [ZenQuotes API](https://zenquotes.io/) dengan kutipan cadangan otomatis saat perangkat offline.
- **Manajemen Tugas (`tasks`)**
  - Tambah, ubah, hapus, dan tandai tugas selesai.
  - Atribut tugas meliputi judul, mata kuliah, tenggat waktu (`deadline`), dan tingkat prioritas (`low`, `medium`, `high`).
  - Filter daftar tugas berdasarkan status (*Semua*, *Belum*, *Selesai*) dan prioritas.
- **Jadwal Belajar (`schedule`)**
  - Pengelolaan jadwal mingguan dari **Senin** hingga **Minggu**.
  - Informasi mata kuliah, rentang waktu (`HH:mm`), ruangan, dan penanda warna khusus.
- **Timer Fokus (`timer`)**
  - Hitung mundur sesi belajar dengan durasi yang dapat disesuaikan (default **25 menit**, rentang **1–180 menit**).
  - Kontrol **Mulai**, **Jeda**, **Stop**, dan **Ulang**, dengan timer tetap berjalan akurat saat berpindah tab maupun ketika layar mati (berbasis selisih *wall-clock*).
  - Hubungkan sesi fokus ke tugas tertentu dari daftar tugas, simpan otomatis ke riwayat sesi, dan ubah judul sesi dari riwayat.
- **Catatan Belajar (`notes`)**
  - Buat, baca detail, perbarui, dan hapus catatan materi.
  - Pencarian catatan dan filter berdasarkan mata kuliah.
- **Statistik & Profil (`stats`)**
  - Ringkasan metrik belajar dan grafik aktivitas belajar **7 hari terakhir** menggunakan `fl_chart`.
  - Halaman profil untuk melihat informasi akun, ringkasan statistik, dan keluar (*logout*).

---

## Teknologi & Dependensi

| Komponen | Teknologi / Paket |
| --- | --- |
| Framework | Flutter (Dart SDK `^3.13.7`) |
| State Management | `provider` (`^6.1.5+1`) |
| Backend & Autentikasi | `firebase_core` (`^5.1.0`), `firebase_auth` (`^7.0.1`), `cloud_firestore` (`^7.1.0`) |
| Grafik Statistik | `fl_chart` (`^1.3.1`) |
| HTTP Client | `http` (`^1.6.0`) |
| Format Tanggal | `intl` (`^0.20.3`) |
| Linting & Testing | `flutter_lints` (`^6.0.0`), `flutter_test` |

---

## Struktur Proyek

```text
lib/
├── app.dart                     # Konfigurasi MultiProvider, tema, dan MaterialApp
├── firebase_options.dart        # Konfigurasi Firebase platform
├── main.dart                    # Entry point & inisialisasi Firebase
├── core/
│   ├── constants/               # Konstanta nama koleksi Firestore & default value
│   └── theme/                   # Tema aplikasi "Calm Focus" (AppColors & AppTheme)
├── features/
│   ├── auth/                    # AuthGate, login, dan registrasi
│   ├── home/                    # MainNavigation (5 tab), Beranda, dan tab Lainnya
│   ├── notes/                   # CRUD catatan belajar, detail, dan filter
│   ├── schedule/                # CRUD jadwal belajar mingguan
│   ├── stats/                   # Statistik 7 hari terakhir & halaman profil
│   ├── tasks/                   # CRUD tugas, filter status & prioritas
│   └── timer/                   # Timer fokus (PomodoroProvider) & riwayat sesi
├── models/                      # Model data (Task, Schedule, Note, Session)
└── services/                    # AuthService & QuoteService (ZenQuotes API)
```
---

## Cara Menjalankan

### Prasyarat
- [Flutter SDK](https://docs.flutter.dev/get-started/install) terpasang (kompatibel dengan Dart SDK `^3.13.7`)
- Android Studio / emulator Android atau perangkat fisik Android (konfigurasi Firebase saat ini menargetkan platform **Android** melalui `firebase.json` dan `android/app/google-services.json`)

### Langkah Instalasi

1. **Clone repositori**
   ```bash
   git clone https://github.com/AhmadRafly0/StudyFlow.git
   cd StudyFlow
   ```

2. **Pasang dependensi**
   ```bash
   flutter pub get
   ```

3. **Jalankan aplikasi**
   ```bash
   flutter run
   ```

---

## Pengujian & Analisis Kode

Jalankan analisis statis dan seluruh unit/widget test yang tersedia di direktori `test/`:

```bash
flutter analyze
flutter test
```
