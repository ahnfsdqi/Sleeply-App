# <div align="center">

# 

# \# Sleeply

# 

# \*\*Aplikasi manajemen jadwal tidur sehat, Sleep Lock otomatis, pemutar musik relaksasi, dan pelacak durasi tidur real-time.\*\*

# 

# \[!\[Flutter](https://img.shields.io/badge/Flutter-Framework-02569B?logo=flutter\&logoColor=white)](https://flutter.dev)

# \[!\[Dart](https://img.shields.io/badge/Dart-%5E3.13.4-0175C2?logo=dart\&logoColor=white)](https://dart.dev)

# \[!\[Firebase](https://img.shields.io/badge/Firebase-Auth%20%26%20Firestore-FFCA28?logo=firebase\&logoColor=black)](https://firebase.google.com)

# \[!\[Android](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android\&logoColor=white)](#teknologi--arsitektur)

# \[!\[Release](https://img.shields.io/badge/Release-GitHub%20Releases-181717?logo=github\&logoColor=white)](https://github.com/ahnafsidqi/Sleeply-App/releases)

# 

# \[Fitur Utama](#fitur-utama) · \[Teknologi \& Arsitektur](#teknologi--arsitektur) · \[Instalasi](#instalasi--menjalankan-proyek) · \[Unduh APK](#unduh-apk) · \[Tim Pengembang](#tim-pengembang)

# 

# </div>

# 

# \---

# 

# \## Tentang Sleeply

# 

# \*\*Sleeply\*\* adalah aplikasi Android berbasis Flutter yang dirancang untuk membantu pengguna membangun rutinitas tidur yang lebih sehat dan konsisten. Sleeply menggabungkan pengelolaan jadwal tidur, pengingat otomatis, penguncian layar (\*Sleep Lock\*) dengan nama layar \*\*"Sleep Well"\*\*, pemutar musik relaksasi, alarm bangun, serta pelacakan dan pelaporan durasi tidur secara \*real-time\*.

# 

# Aplikasi ini mengintegrasikan layanan cloud Firebase untuk autentikasi dan sinkronisasi data dengan dukungan penyimpanan lokal, sehingga jadwal, riwayat, pengaturan, dan sesi tidur aktif tetap dapat diakses di perangkat. Fitur inti Android seperti \*\*AlarmManager\*\*, \*\*Foreground Service\*\*, \*\*Device Administrator\*\*, izin overlay, dan notifikasi lokal diimplementasikan melalui Kotlin native agar Sleep Lock tetap berjalan meskipun aplikasi ditutup atau berada di latar belakang.

# 

# \---

# 

# \## Fitur Utama

# 

# \### 1. Autentikasi Firebase \& Google Sign-In

# 

# \- Registrasi dan login menggunakan \*\*email dan password\*\* melalui Firebase Authentication.

# \- Login cepat menggunakan \*\*Google Sign-In\*\* native pada Android/iOS dan popup Firebase pada platform web.

# \- Pemulihan sesi otomatis saat aplikasi dibuka kembali, logout aman, serta pengelolaan profil pengguna (nama dan foto profil).

# \- Data pengguna disimpan di bawah koleksi Firestore `users/{uid}`.

# \- Dukungan mode lokal menggunakan cache perangkat apabila konfigurasi Firebase belum tersedia atau perangkat sedang offline.

# 

# \### 2. Manajemen Jadwal Tidur \& Alarm Otomatis

# 

# \- Tambah, ubah, hapus, dan aktifkan/nonaktifkan jadwal tidur dengan label, jam tidur, jam bangun, pilihan hari, musik tidur, dan nada alarm bangun.

# \- Validasi jadwal untuk mencegah konflik/overlap antar-jadwal aktif, termasuk jadwal yang melewati tengah malam.

# \- Aturan \*\*cutoff hari tidur pukul 04:00 pagi\*\*: sesi yang dimulai pukul 00:00–03:59 dihitung sebagai bagian dari tanggal tidur malam sebelumnya.

# \- Target durasi tidur harian yang dapat diatur dalam rentang \*\*4–8 jam\*\*.

# \- Penjadwalan Sleep Lock menggunakan \*\*Android AlarmManager\*\* melalui `SleepLockAlarmScheduler` dan `SleepLockAlarmReceiver`, dengan dukungan exact alarm dan fallback inexact untuk Android 12+.

# \- \*\*Foreground Service\*\* `SleepLockGuardService` menjaga Sleep Lock tetap aktif dan mengembalikan layar Sleep Well ke depan saat layar dinyalakan atau perangkat dibuka kembali.

# \- Pengingat tidur sebelum jadwal dan alarm bangun menggunakan `flutter\_local\_notifications` dengan zona waktu `Asia/Jakarta`.

# \- Pengaturan pengingat (termasuk interval kustom), snooze, dan pengulangan alarm (\*\*3 kali\*\*, \*\*5 kali\*\*, atau \*\*terus menerus\*\* dengan pengaman maksimal 60 menit).

# 

# \### 3. Layar Kunci "Sleep Well" \& Device Admin

# 

# \- Layar \*\*Sleep Well\*\* menampilkan waktu berjalan, jadwal tidur aktif, musik tidur yang sedang diputar, serta status sesi tidur.

# \- Penguncian layar otomatis memanfaatkan \*\*Android Device Administrator\*\* (`DevicePolicyManager.lockNow()`) melalui MethodChannel native.

# \- Pengecekan dan permintaan izin \*\*Device Admin\*\*, \*\*izin overlay\*\*, serta \*\*full-screen intent\*\* dengan panduan langsung di dalam aplikasi.

# \- \*\*Math Unlock\*\* untuk keluar dari Sleep Lock secara terkontrol:

# &#x20; - Kondisi lembur (< 60 menit): pilihan \*\*Tunda 60 Menit\*\* atau \*\*Batalkan Sesi\*\*.

# &#x20; - Kondisi bangun lebih awal (≥ 60 menit): pilihan \*\*Akhiri \& Simpan Sesi Tidur\*\* atau \*\*Koreksi Jam Mulai\*\* dengan pratinjau durasi real-time.

# \- Alarm bangun dengan snooze yang dapat disesuaikan, pemutaran nada alarm berulang, dan pencatatan riwayat tidur otomatis setelah sesi selesai.

# \- Pemulihan sesi Sleep Lock aktif dari penyimpanan lokal setelah aplikasi ditutup paksa atau proses dihentikan sistem.

# 

# \### 4. Musik Relaksasi Jamendo API + Mode Bawaan Offline

# 

# \- Pencarian musik instrumental melalui \*\*Jamendo API v3\*\* dengan filter durasi 120–300 detik, metadata artis/genre, artwork, dan tautan sumber lagu.

# \- Pemutaran streaming menggunakan `just\_audio` dengan dukungan fade-in dan pemutaran berulang selama sesi tidur.

# \- \*\*Lima lagu tidur offline bawaan\*\* yang disintesis langsung di perangkat menggunakan `WavSynthesizer` (PCM WAV 22.050 Hz):

# &#x20; - Hujan Malam Tenang

# &#x20; - Ombak Laut Lembut

# &#x20; - Hutan Malam

# &#x20; - Lo-fi Sleep Beats Offline

# &#x20; - Nada Meditasi Hangat

# \- Fallback otomatis ke musik offline apabila perangkat tidak memiliki koneksi internet, permintaan API gagal/timeout, atau streaming tidak dapat diputar.

# \- \*\*10 nada alarm bangun\*\* yang dapat dipilih dan diputar ulang sesuai pengaturan pengulangan alarm.

# 

# \### 5. Pelacakan, Laporan \& Grafik Durasi Tidur Real-Time

# 

# \- \*\*Dashboard\*\* menampilkan jadwal tidur aktif, hitungan mundur sesi, ringkasan riwayat terbaru, dan ringkasan pencapaian target mingguan.

# \- \*\*Riwayat Tidur\*\* menampilkan catatan sesi tidur dengan pagination Firestore (`limit(8)`), filter tampilan, serta cache lokal untuk akses offline.

# \- \*\*Laporan Tidur\*\* menyediakan periode harian, mingguan, bulanan, tahunan, semua data, dan rentang kustom.

# \- Grafik batang interaktif menggunakan `fl\_chart`, lengkap dengan garis target durasi tidur dan detail sesi saat batang grafik diketuk.

# \- Ringkasan statistik meliputi rata-rata durasi tidur, total durasi, dan capaian target harian.

# \- Agregasi laporan per tanggal tidur efektif, termasuk penggabungan beberapa sesi pada tanggal yang sama dan guard clause untuk data kosong agar tidak menghasilkan `NaN` atau pembagian nol.

# 

# \### 6. Personalisasi \& Pengalaman Pengguna

# 

# \- Tema terang dan gelap dengan palet warna serta tipografi \*\*Plus Jakarta Sans\*\* dan \*\*DM Sans\*\* melalui Google Fonts.

# \- Maskot dan komponen UI kustom Sleeply, termasuk kartu bergaya \*hard shadow\*, tombol pill, navigasi mengambang, dan animasi transisi.

# \- Pengaturan target tidur, notifikasi \& alarm, izin sistem, profil pengguna, serta panduan penggunaan aplikasi.

# \- Onboarding interaktif dan layar splash untuk memperkenalkan alur Sleeply kepada pengguna baru.

# 

# \---

# 

# \## Teknologi \& Arsitektur

# 

# \### Teknologi yang Digunakan

# 

# | Kategori | Teknologi / Paket | Peran dalam Proyek |

# |---|---|---|

# | \*\*Framework \& Bahasa\*\* | Flutter, Dart `^3.13.4` | UI, animasi, navigasi, dan seluruh logika aplikasi |

# | \*\*State Management\*\* | `provider` | Mengelola state reaktif melalui `ChangeNotifier` untuk Auth, Schedule, History, Report, Settings, dan SleepSession |

# | \*\*Autentikasi\*\* | `firebase\_core`, `firebase\_auth`, `google\_sign\_in` | Login email/password, Google Sign-In, pemulihan sesi, dan logout |

# | \*\*Cloud Database\*\* | `cloud\_firestore` | Penyimpanan jadwal dan riwayat tidur dengan offline persistence |

# | \*\*Penyimpanan Lokal\*\* | `shared\_preferences`, `path\_provider`, `flutter\_dotenv` | Cache jadwal/riwayat/pengaturan/sesi aktif, file avatar, serta konfigurasi `.env` |

# | \*\*Audio \& Media\*\* | `just\_audio`, `http`, `WavSynthesizer` (kustom) | Streaming musik Jamendo, fallback WAV offline, dan sintesis nada alarm |

# | \*\*Notifikasi \& Penjadwalan\*\* | `flutter\_local\_notifications`, `timezone`, Android `AlarmManager` | Pengingat tidur, alarm bangun, dan pemicu Sleep Lock otomatis |

# | \*\*Android Native\*\* | Kotlin, MethodChannel, `AlarmManager`, Foreground Service, `DevicePolicyManager` | Sleep Lock guard, penguncian layar, overlay/full-screen intent, dan device admin |

# | \*\*UI \& Visualisasi\*\* | `fl\_chart`, `google\_fonts`, `lucide\_icons\_flutter`, `intl` | Grafik laporan, tipografi, ikon, dan format tanggal/angka Indonesia |

# | \*\*Pendukung\*\* | `image\_picker`, `url\_launcher` | Pemilihan foto profil dan pembukaan halaman sumber lagu |

# | \*\*Testing \& Kualitas\*\* | `flutter\_test`, `flutter\_lints` | Pengujian unit/widget dan analisis statis kode |

# 

# \### Alur Arsitektur

# 

# Sleeply menggunakan pendekatan \*\*Layered Architecture\*\* dengan pemisahan tanggung jawab antara presentasi, state, layanan, dan model data:

# 

# ```text

# lib/main.dart

# &#x20;  │

# &#x20;  ├── flutter\_dotenv (.env)

# &#x20;  ├── FirebaseBootstrap (Auth + Firestore + offline persistence)

# &#x20;  ├── LocalCacheService (SharedPreferences)

# &#x20;  └── NotificationService (flutter\_local\_notifications + timezone)

# &#x20;            │

# &#x20;            ▼

# &#x20;      MultiProvider

# &#x20;  ┌─────┼────────┬──────────┬──────────┬──────────────┐

# &#x20;  │     │        │          │          │              │

# &#x20;Auth  Schedule History   Report   Settings     SleepSession

# Provider Provider Provider Provider Provider       Provider

# &#x20;  │     │        │          │          │              │

# &#x20;  └─────┴────────┴──────────┴──────────┴──────────────┘

# &#x20;            │

# &#x20;            ▼

# &#x20;     Screens \& Widgets

# &#x20;            │

# &#x20;            ▼

# &#x20;        Services

# &#x20;  ┌─────────┼─────────────┬──────────────┐

# &#x20;  │         │             │              │

# Firebase  Jamendo API   Local Cache   Android Native

# Auth/DB   (HTTP/Audio)  (Prefs/Files)  (MethodChannel/Kotlin)

# ```

# 

# \- \*\*Presentation Layer (`lib/screens/`, `lib/widgets/`, `lib/theme/`)\*\* — menangani tampilan, interaksi pengguna, animasi, dan validasi visual.

# \- \*\*State \& Business Logic Layer (`lib/providers/`, `lib/utils/`)\*\* — mengelola state reaktif dan aturan bisnis seperti validasi jadwal, cutoff 04:00, target tidur 4–8 jam, Math Unlock, serta agregasi laporan.

# \- \*\*Service Layer (`lib/services/`)\*\* — menjembatani aplikasi dengan Firebase, Jamendo API, penyimpanan lokal, notifikasi, audio, dan fitur native Android.

# \- \*\*Model Layer (`lib/models/`)\*\* — model data immutable dengan serialisasi JSON/Firestore: `UserProfile`, `SleepSchedule`, `SleepRecord`, `ItunesTrack`, `WakeAlarmTone`, `AppSettings`, dan `ActiveSleepSession`.

# 

# \### Struktur Proyek

# 

# ```text

# Sleeply - App/

# ├── lib/

# │   ├── main.dart

# │   ├── app.dart

# │   ├── models/                 # Model data \& serialisasi JSON/Firestore

# │   ├── providers/              # State management: Auth, Schedule, History, Report, Settings, SleepSession

# │   ├── screens/                # Splash, Onboarding, Auth, Dashboard, Jadwal, Riwayat, Laporan, Pengaturan, Sleep Lock, Wake Alarm

# │   ├── services/               # Firebase, Auth, Firestore, LocalCache, Jamendo, Audio, Notification, DeviceAdmin

# │   ├── theme/                  # Palet warna, tipografi, dekorasi UI

# │   ├── utils/                  # Validator tidur, formatter tanggal, WavSynthesizer

# │   └── widgets/                # Komponen UI reusable, modal, grafik, maskot, navigasi

# ├── android/

# │   └── app/src/main/

# │       ├── AndroidManifest.xml

# │       ├── res/xml/device\_admin\_policies.xml

# │       └── kotlin/id/ac/unida/sleeply/sleeply/

# │           ├── MainActivity.kt

# │           ├── SleepLockAlarmReceiver.kt

# │           ├── SleepLockAlarmScheduler.kt

# │           ├── SleepLockEventReceiver.kt

# │           ├── SleepLockGuardService.kt

# │           └── SleeplyDeviceAdminReceiver.kt

# ├── assets/

# │   └── icon/sleeply\_icon.png

# ├── test/                       # Unit test validator, laporan, dan widget test

# ├── .env.example                # Template konfigurasi lingkungan

# ├── pubspec.yaml

# ├── AUDIT\_SLEEPLY.md            # Laporan audit performa \& ukuran aplikasi

# └── ARCHITECTURE.md             # Dokumen arsitektur proyek

# ```

# 

# > \*\*Catatan:\*\* Nama `ItunesTrack` dan file `itunes\_service.dart` dipertahankan untuk kompatibilitas dengan jadwal lama, namun implementasi aktif saat ini menggunakan \*\*Jamendo API\*\* dan katalog offline bawaan Sleeply.

# 

# \### Kontrak Native Android

# 

# Fitur native Android diakses melalui MethodChannel `id.ac.unida.sleeply/device\_admin`. Kontrak ini mencakup pengecekan/permintaan izin Device Admin, penguncian layar (`lockNow()`), izin overlay, sinkronisasi jadwal AlarmManager, serta konsumsi pemicu Sleep Lock yang tertunda. Implementasi native berada di `MainActivity.kt` dan kelas pendukung di direktori Kotlin aplikasi.

# 

# \---

# 

# \## Instalasi \& Menjalankan Proyek

# 

# \### Prasyarat

# 

# \- \*\*Flutter SDK\*\* dengan versi Dart sesuai `pubspec.yaml` (`^3.13.4`)

# \- \*\*Android Studio / Android SDK\*\* dengan dukungan `compileSdk 37`

# \- \*\*Java 17\*\*

# \- \*\*Git\*\*

# \- Perangkat Android fisik atau emulator untuk pengujian fitur Sleep Lock, Device Admin, overlay, dan notifikasi

# \- Proyek \*\*Firebase\*\* dengan layanan Authentication (Email/Password dan Google) serta Cloud Firestore

# \- Opsional: \*\*Jamendo Client ID\*\* untuk pencarian musik online

# 

# \### Langkah Instalasi

# 

# 1\. \*\*Clone repositori dan masuk ke folder proyek\*\*

# 

# &#x20;  ```bash

# &#x20;  git clone https://github.com/ahnafsidqi/Sleeply-App.git

# &#x20;  cd Sleeply-App

# &#x20;  ```

# 

# 2\. \*\*Pasang dependency Flutter\*\*

# 

# &#x20;  ```bash

# &#x20;  flutter pub get

# &#x20;  ```

# 

# 3\. \*\*Siapkan konfigurasi lingkungan\*\*

# 

# &#x20;  Salin template `.env.example` menjadi `.env`:

# 

# &#x20;  \*\*Windows PowerShell:\*\*

# 

# &#x20;  ```powershell

# &#x20;  Copy-Item .env.example .env

# &#x20;  ```

# 

# &#x20;  \*\*macOS/Linux:\*\*

# 

# &#x20;  ```bash

# &#x20;  cp .env.example .env

# &#x20;  ```

# 

# &#x20;  Lalu isi variabel Firebase Web di `.env`:

# 

# &#x20;  ```env

# &#x20;  FIREBASE\_WEB\_API\_KEY=...

# &#x20;  FIREBASE\_WEB\_APP\_ID=...

# &#x20;  FIREBASE\_MESSAGING\_SENDER\_ID=...

# &#x20;  FIREBASE\_PROJECT\_ID=...

# &#x20;  FIREBASE\_AUTH\_DOMAIN=...

# &#x20;  FIREBASE\_STORAGE\_BUCKET=...

# &#x20;  GOOGLE\_SIGNIN\_WEB\_CLIENT\_ID=...

# &#x20;  ITUNES\_COUNTRY=ID

# &#x20;  ```

# 

# &#x20;  Nilai `FIREBASE\_\*` dapat diambil dari pengaturan aplikasi Web pada Firebase Console. Variabel `GOOGLE\_SIGNIN\_WEB\_CLIENT\_ID` dan `ITUNES\_COUNTRY` dipertahankan untuk kompatibilitas konfigurasi.

# 

# &#x20;  > Jangan commit file `.env` karena berisi konfigurasi sensitif dan sudah tercantum di `.gitignore`.

# 

# 4\. \*\*Tambahkan konfigurasi Firebase Android\*\*

# 

# &#x20;  Unduh file `google-services.json` dari Firebase Console untuk package name:

# 

# &#x20;  ```text

# &#x20;  id.ac.unida.sleeply.sleeply

# &#x20;  ```

# 

# &#x20;  Letakkan file tersebut di:

# 

# &#x20;  ```text

# &#x20;  android/app/google-services.json

# &#x20;  ```

# 

# &#x20;  Pastikan pula SHA-1/SHA-256 sidik jari debug/rilis perangkat sudah didaftarkan di Firebase jika menggunakan Google Sign-In Android.

# 

# 5\. \*\*Opsional — atur Jamendo Client ID\*\*

# 

# &#x20;  Aplikasi membaca `JAMENDO\_CLIENT\_ID` melalui compile-time define. Untuk memakai client ID milik sendiri, jalankan:

# 

# &#x20;  ```bash

# &#x20;  flutter run --dart-define=JAMENDO\_CLIENT\_ID=<client-id-jamendo-anda>

# &#x20;  ```

# 

# &#x20;  Untuk build release:

# 

# &#x20;  ```bash

# &#x20;  flutter build apk --release --dart-define=JAMENDO\_CLIENT\_ID=<client-id-jamendo-anda>

# &#x20;  ```

# 

# 6\. \*\*Jalankan aplikasi\*\*

# 

# &#x20;  ```bash

# &#x20;  flutter run

# &#x20;  ```

# 

# &#x20;  Hasil build APK release tersimpan di:

# 

# &#x20;  ```text

# &#x20;  build/app/outputs/flutter-apk/app-release.apk

# &#x20;  ```

# 

# &#x20;  Untuk APK berukuran lebih kecil per arsitektur perangkat, Anda dapat menggunakan:

# 

# &#x20;  ```bash

# &#x20;  flutter build apk --release --split-per-abi

# &#x20;  ```

# 

# 7\. \*\*Jalankan pemeriksaan kualitas\*\*

# 

# &#x20;  ```bash

# &#x20;  flutter analyze

# &#x20;  flutter test

# &#x20;  ```

# 

# > \*\*Catatan perizinan Android:\*\* Sleep Lock membutuhkan izin \*\*Device Administrator\*\*, \*\*overlay\*\* (`SYSTEM\_ALERT\_WINDOW`), \*\*notifikasi\*\*, dan \*\*alarm presisi\*\* (`SCHEDULE\_EXACT\_ALARM`). Sleeply akan memandu permintaan izin tersebut melalui halaman Pengaturan \& Izin Sistem. Untuk meng-uninstall aplikasi, nonaktifkan Device Administrator terlebih dahulu.

# 

# \---

# 

# \## Unduh APK

# 

# APK rilis Sleeply tersedia di halaman \*\*GitHub Releases\*\*:

# 

# \*\*\[https://github.com/ahnafsidqi/Sleeply-App/releases](https://github.com/ahnafsidqi/Sleeply-App/releases)\*\*

# 

# Unduh berkas APK terbaru, aktifkan pemasangan dari sumber tidak dikenal bila diperlukan, lalu pasang di perangkat Android. Setelah terpasang, buka aplikasi dan ikuti panduan onboarding serta permintaan izin sistem untuk mengaktifkan fitur Sleep Lock dan alarm otomatis.

# 

# \---

# 

# \## Tim Pengembang

# 

# | Nama | GitHub |

# |---|---|

# | \*\*Naufal Ahnafussidqi\*\* | \[@ahnafsidqi](https://github.com/ahnafsidqi) |

# | \*\*Galih Muhammad Alfa Risky\*\* | \[@PeterBen0](https://github.com/PeterBen0) |

# | \*\*Aditya Bagus\*\* | \[@adityaabagus046-jpg](https://github.com/adityaabagus046-jpg) |

# 

# \---

# 

# \## Dokumentasi Tambahan

# 

# \- \[`AUDIT\_SLEEPLY.md`](AUDIT\_SLEEPLY.md) — Laporan audit statis ukuran APK, performa runtime Dart, performa native Android, serta prioritas rekomendasi optimasi.

# \- \[`ARCHITECTURE.md`](ARCHITECTURE.md) — Rancangan arsitektur, pemetaan layer, struktur folder, dan skenario edge case aplikasi.

# 

# \---

# 

# <div align="center">

# 

# Dibuat dengan ❤️ menggunakan \*\*Flutter\*\*, \*\*Firebase\*\*, dan \*\*Kotlin Native Android\*\*.

# 

# </div>



