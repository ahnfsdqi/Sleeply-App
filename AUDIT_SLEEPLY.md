# Laporan Audit Proyek Sleeply

**Sifat audit:** statis, tanpa mengubah file proyek apa pun. Working tree tetap bersih sebelum laporan ini dibuat. Analisis ukuran memakai APK release yang sudah ada (`build/app/outputs/flutter-apk/app-release.apk`); tidak dilakukan profiling runtime di perangkat.

## Ringkasan Eksekutif

- **APK besar terutama karena format universal/fat APK dengan 3 ABI**, bukan karena folder `assets/`. Total APK **59,4 MiB (62.321.386 byte)**; **54,28 MiB** di antaranya adalah library native untuk `arm64-v8a`, `armeabi-v7a`, dan `x86_64`.
- **Folder `assets/` hanya 1,28 MB** dan berisi satu file ikon. File itu tidak dideklarasikan sebagai Flutter asset, hanya dipakai `flutter_launcher_icons` saat build.
- **Penyebab utama berat runtime/baterai:** ticker global 1 detik yang selalu `notifyListeners()`, rebuild layar Sleep Lock setiap detik di atas `BackdropFilter` blur penuh layar, animasi maskot yang berjalan terus-menerus, sintesis WAV sinkron di main isolate, streaming audio tanpa cache, dan pengambilan seluruh riwayat Firestore untuk laporan.
- **Rekomendasi paling berdampak:**
  1. Rilis dengan **AAB** atau **`--split-per-abi`** → perkiraan APK per perangkat turun dari ~59 MiB menjadi **~20–25 MiB**.
  2. Pisahkan/persempit rebuild dan hentikan ticker saat tidak diperlukan; hapus blur layar penuh di Sleep Lock.
  3. Ganti animasi maskot menjadi blink event-driven, bukan `repeat()` 60 fps.
  4. Pindahkan sintesis WAV ke isolate/cache atau bundel audio pendek siap pakai.
  5. Batasi query laporan Firestore per rentang tanggal dan jangan simpan seluruh riwayat sebagai satu JSON di SharedPreferences.

---

## 1. Paket & Teknologi Berdasarkan Fungsi

Runtime utama: **Flutter + Dart SDK `^3.13.4`**, **Kotlin 2.4.20**, Android Gradle Plugin **9.1.1**, Gradle **9.3.1**, `compileSdk 37`, Java 17. Total paket terkunci di `pubspec.lock`: **137 paket** termasuk transitif.

| Fungsi | Paket / Teknologi | Versi | Peran di proyek |
|---|---|---|---|
| **Framework & UI/Animasi** | Flutter SDK | — | Seluruh UI, navigation manual, `CustomPainter`, animasi implisit/eksplisit |
| | `google_fonts` | 9.0.0 | Font Plus Jakarta Sans & DM Sans di `theme/sleeply_theme.dart`; tanpa font lokal di pubspec sehingga bergantung fetch/cache runtime |
| | `fl_chart` | 1.3.2 | Grafik laporan tidur |
| | `lucide_icons_flutter` | 4.0.5 | Ikon UI |
| | `cupertino_icons` | 1.0.9 | Ikon gaya Cupertino |
| | `intl` | 0.20.3 | Format tanggal/angka |
| | `flutter_launcher_icons` | 0.14.4 (dev) | Generate ikon launcher Android dari `assets/icon/sleeply_icon.png` |
| **State Management** | `provider` | 6.1.5+1 | 7 `ChangeNotifier` + 3 `Provider` biasa di `main.dart` |
| **Autentikasi** | `firebase_core` | 5.2.0 | Inisialisasi Firebase |
| | `firebase_auth` | 7.1.0 | Email/password, sesi Firebase, Google credential |
| | `google_sign_in` | 7.2.0 | Login Google native Android/iOS; web memakai popup Firebase |
| **Backend / Cloud Database** | `cloud_firestore` | 7.2.0 | Simpan jadwal & riwayat tidur di bawah `users/{uid}` |
| **Audio / Media** | `just_audio` | 0.10.6 | Streaming musik Jamendo dan pemutaran WAV lokal |
| | `http` | 1.6.0 | Klien REST Jamendo |
| | `image_picker` | 1.2.4 | Ambil foto profil dari galeri |
| | `path_provider` | 2.1.6 | Direktori sementara untuk file WAV dan avatar |
| | `url_launcher` | 6.3.3 | Buka halaman sumber lagu Jamendo di browser eksternal |
| | `WavSynthesizer` (kustom) | — | Membuat WAV relaksasi offline & nada alarm 22.050 Hz di Dart |
| **Penyimpanan Lokal** | `shared_preferences` | 2.5.6 | Cache user, jadwal, riwayat, pengaturan, sesi aktif dalam JSON |
| | `path_provider` | 2.1.6 | File avatar persisten & file audio sementara |
| | `flutter_dotenv` | 6.0.2 | Memuat `.env`; file `.env` ikut dibundel sebagai Flutter asset |
| **Background Service / Native Android** | `flutter_local_notifications` | 23.0.4 | Notifikasi pengingat tidur, alarm bangun, tepat waktu |
| | `timezone` | 0.11.2 | Zona waktu `Asia/Jakarta` untuk penjadwalan notifikasi |
| | Kotlin native / MethodChannel | — | `SleepLockGuardService`, `SleepLockEventReceiver`, `SleeplyDeviceAdminReceiver`, `MainActivity`; channel `id.ac.unida.sleeply/device_admin` |
| | AndroidX/Play Services/Firebase SDK | transitif | Device Admin, overlay, full-screen intent, Firestore/Auth |

**Alur state:** `main.dart` menginisialisasi `.env` → Firebase → `SharedPreferences` → notifikasi → provider. Jika Firebase gagal/offline, aplikasi turun ke mode lokal (`FirebaseBootstrap.isAvailable = false`).

---

## 2. API & Layanan Eksternal

| Layanan / Endpoint | File Pemanggil | Kegunaan | Catatan |
|---|---|---|---|
| **Jamendo API v3** — `https://api.jamendo.com/v3.0/tracks/` | `lib/services/itunes_service.dart` (`searchSongs`, `getTrackById`, `enrichTrack`) | Cari musik instrumental 120–300 detik, ambil metadata lagu dari ID tersimpan, lengkapi URL streaming | Timeout 15 detik; `client_id` dibaca lewat `String.fromEnvironment('JAMENDO_CLIENT_ID')` dengan **fallback hardcoded** di source; bukan dari `.env`. Query dibatasi `limit=30` dan diproses di memori; katalog tidak dipersistenkan |
| **Pemanggil Jamendo** | `lib/providers/schedule_provider.dart` (`searchItunesSongs`, `ensureTrackMetadata`), `lib/services/audio_service.dart` (`playItunesTrack` → `enrichTrack`), `lib/widgets/modals/sleep_music_picker_modal.dart` | Trigger pencarian saat modal dibuka/user mencari; memutar preview; melengkapi metadata saat lagu diputar | `enrichTrack` langsung mengembalikan track jika `previewUrl` sudah ada; jika kosong memanggil API lagi/rekomendasi |
| **Streaming audio & artwork Jamendo** | `lib/services/audio_service.dart` (`_player.setUrl`), `lib/services/itunes_service.dart` (membangun `previewUrl`/`artworkUrl100`/`trackPageUrl`), `lib/widgets/modals/sleep_music_picker_modal.dart` (`Image.network`) | Streaming musik tidur/preview dan gambar cover | Audio tidak di-cache; setiap pemutaran mengambil ulang dari URL. Fallback offline memakai WAV sintetis lokal |
| **Jamendo track page** — `https://www.jamendo.com/track/{id}` | `lib/widgets/modals/sleep_music_picker_modal.dart` (`launchUrl(... externalApplication)`) | Membuka halaman sumber/lisensi lagu di browser | Hanya URL HTTPS yang diizinkan |
| **Google Fonts** (runtime fetch font) | `lib/theme/sleeply_theme.dart` | Memuat Plus Jakarta Sans & DM Sans untuk 9 text style tema | Tidak ada file font lokal di `pubspec.yaml`; first-run/offline dapat bergantung cache Google Fonts |
| **Firebase Authentication** | `lib/services/auth_service.dart` via `lib/services/firebase_bootstrap.dart`; UI: `lib/screens/auth_screen.dart`, `lib/providers/auth_provider.dart` | Registrasi/login email, restore sesi, logout, update `displayName` | Android membaca `android/app/google-services.json` (lokal, gitignored); Web memakai 6 key `FIREBASE_WEB_*` dari `.env`. Tanpa Firebase, login email menjadi profil lokal `local-*`; login Google melempar error |
| **Google Sign-In** | `lib/services/auth_service.dart` (`signInWithGoogle`) | Android/iOS: `GoogleSignIn.instance.initialize()` → `authenticate()` → ambil token → `FirebaseAuth.signInWithCredential`. Web: `FirebaseAuth.signInWithPopup(GoogleAuthProvider())` | Dipicu tombol Google di `auth_screen.dart`. `GOOGLE_SIGNIN_WEB_CLIENT_ID` ada di `.env.example` tetapi tidak ditemukan dipakai langsung di kode Dart |
| **Cloud Firestore** | `lib/services/firestore_service.dart`; pemanggil `lib/providers/schedule_provider.dart`, `lib/providers/history_provider.dart`, `lib/providers/report_provider.dart` | Koleksi `users/{uid}/schedules` dan `users/{uid}/sleep_history`: baca/tulis/hapus jadwal dan riwayat | Persistence offline aktif dengan `CACHE_SIZE_UNLIMITED` di `firebase_bootstrap.dart`. Riwayat normal dipaginasi `limit(8)`, tetapi laporan memanggil `fetchAllHistoryForReport()` tanpa batas |
| **URL avatar eksternal** | `lib/screens/main_shell_screen.dart` (`Image.network`), `lib/screens/settings_screen.dart` (`Image.network`), `lib/widgets/modals/profile_edit_modal.dart` (`Image.network`) | Menampilkan foto profil Google (`photoURL`) atau avatar remote | Tidak memakai `cacheWidth`/`cacheHeight`; avatar lokal memakai `Image.file` |
| **Google Play Services / Firebase SDKs** | Plugin native hasil build | Auth, Firestore, Google Identity, notifikasi Android | Menyumbang besar ke `classes.dex` dan dependensi native |
| **Sistem Android lokal (bukan API internet)** | `lib/services/device_admin_service.dart` + Kotlin native; `lib/services/notification_service.dart` | Device Admin, `lockNow()`, izin overlay, full-screen intent, notifikasi/alarm lokal, izin exact alarm | MethodChannel `id.ac.unida.sleeply/device_admin`; semua izin tercantum di `AndroidManifest.xml` |
| **Build-time saja** | `android/settings.gradle.kts` | Mengunduh plugin/dependensi dari Google Maven, Maven Central, Gradle Plugin Portal | Tidak dipanggil saat aplikasi berjalan |

**Catatan konfigurasi & keamanan:**

- `.env` dibundel ke APK karena tercantum di `flutter.assets` (`pubspec.yaml`). Nilainya dapat diekstrak dari APK. Untuk Android produksi, pertimbangkan `--dart-define` atau hanya memuat konfigurasi web saat platform web.
- `.env.example` memuat `GOOGLE_SIGNIN_WEB_CLIENT_ID` dan `ITUNES_COUNTRY`; keduanya tidak ditemukan dipakai di kode Dart saat ini. `JAMENDO_CLIENT_ID` justru tidak ada di `.env` dan memakai compile-time define + fallback hardcoded.
- Penamaan lama masih banyak menyebut **iTunes/Openverse** di komentar dan teks UI (`onboarding_screen.dart`, `schedule_list_screen.dart`, `settings_screen.dart`, `splash_screen.dart`, `audio_service.dart`), padahal implementasi aktif adalah **Jamendo**. Ini membingungkan pengguna dan mempersulit maintenance.

---

## 3. Analisis Penyebab Berat

### 3.1 Ukuran APK dan `assets/`

**Fakta terukur:**

| Komponen | Ukuran |
|---|---:|
| Total APK release | **62.321.386 byte ≈ 59,4 MiB** |
| `lib/` seluruh ABI | **54,28 MiB** (stored/terkompresi 0%) |
| — `arm64-v8a` (4 file) | 18,40 MB |
| — `armeabi-v7a` (4 file) | 16,07 MB |
| — `x86_64` (4 file) | 19,82 MB |
| `libflutter.so` per ABI | 11,20 MB (arm64), 8,22 MB (armv7), 12,45 MB (x86_64) |
| `libapp.so` per ABI | 7,06 MB (arm64), 7,77 MB (armv7), 7,25 MB (x86_64) |
| `classes.dex` | 4,58 MB → 2,20 MB terkompresi |
| `classes2.dex` | 0,19 MB → 0,08 MB |
| Grup `assets/` di dalam APK | 3,59 MB uncompressed → 1,69 MB compressed |
| Grup `res/` | 0,53 MB → 0,49 MB |
| Folder `assets/` di source | **hanya 1 file: `icon/sleeply_icon.png`, 1.337.664 byte, 1254×1254** |

**Temuan utama:**

1. **Penyebab dominan adalah fat APK 3 ABI.** `flutter build apk --release` default menghasilkan satu APK berisi tiga arsitektur sekaligus. Native library tidak dikompresi di APK, sehingga langsung menyumbang ~54 MiB.
2. **`assets/` bukan penyebab utama.** Hanya ada satu ikon sumber 1,28 MB; ikon ini tidak masuk sebagai Flutter asset karena `pubspec.yaml` hanya mendeklarasikan `.env`. Ikon hanya diproses `flutter_launcher_icons` menjadi resource launcher. Grup `assets/` di APK berisi aset runtime Flutter/font/package.
3. **`classes.dex` cukup besar** karena ekosistem Firebase/Auth/Firestore/Google Sign-In/Play Services dan plugin notifikasi/audio, sementara `buildTypes.release` belum mengaktifkan `isMinifyEnabled`/`isShrinkResources`.
4. **Release masih memakai debug signing** dan belum ada splitting ABI/AAB.

**Rekomendasi ukuran APK (urut prioritas):**

1. **Wajib:** distribusikan **AAB** (`flutter build appbundle --release`) atau **APK per ABI** (`flutter build apk --release --split-per-abi`). Ini menghapus duplikasi `libflutter.so`/`libapp.so`/`libdartjni.so` antar-ABI. Estimasi kasar APK `arm64-v8a`: ~20–25 MB, bukan 59 MB.
2. Untuk APK langsung, batasi target ABI: `arm64-v8a` untuk mayoritas perangkat modern; tambahkan `armeabi-v7a` hanya jika perlu perangkat lama; `x86_64` tidak perlu untuk distribusi toko.
3. Aktifkan **R8 minify + shrinkResources** di release, lalu uji dan tambahkan keep-rule untuk Firebase/notifikasi/Kotlin. Potensi penghematan ada di `classes.dex` dan resource.
4. Ganti signing debug dengan **release keystore**; debug signing tidak layak rilis Play Store.
5. Optimalkan ikon sumber (resize/WebP/PNG terkompresi) untuk repo, dan hapus `.env` dari bundled assets bila tidak dibutuhkan di Android.
6. Evaluasi apakah `google_fonts` runtime perlu diganti font lokal; ini lebih untuk menghilangkan ketergantungan jaringan daripada penghematan APK.

### 3.2 Performa Runtime Dart

Temuan dengan dampak terbesar:

1. **Ticker global 1 detik memicu rebuild terus-menerus** — `SleepSessionProvider.startTicker()` (`lib/providers/sleep_session_provider.dart:59-78`) menjalankan `Timer.periodic(Duration(seconds: 1))` dan memanggil `notifyListeners()` **tanpa syarat** di setiap tick, bahkan saat tidak ada sesi aktif atau aplikasi tidak membutuhkan hitungan detik.
   - `DashboardScreen` memakai `context.watch` untuk **5 provider sekaligus** (`ScheduleProvider`, `HistoryProvider`, `ReportProvider`, `SettingsProvider`, `SleepSessionProvider`), sehingga ikut rebuild setiap detik.
   - `MainShellScreen` memakai `IndexedStack` untuk 5 tab (`main_shell_screen.dart:189-205`), sehingga **semua tab tetap ter-mount** dan widget yang mendengarkan provider tetap ikut rebuild walau sedang tidak terlihat.
   - `SleepLockScreen` me-watch 4 provider dan ikut rebuild penuh setiap detik selama sesi tidur.
   - **Dampak:** CPU/GPU bangun tiap detik, alokasi widget/paint berulang, panas dan baterai terkuras, terutama saat Sleep Lock aktif.
   - **Rekomendasi:** hanya `notifyListeners()` saat nilai yang ditampilkan benar-benar berubah; hentikan ticker saat app background/tidak ada countdown aktif; pisahkan countdown ke `ValueNotifier`/`Selector` agar hanya widget teks jam yang rebuild; ganti `context.watch` global dengan `context.select`/`Selector`; jangan memakai `IndexedStack` untuk semua tab berat tanpa `TickerMode`/lazy build.

2. **Blur layar penuh di Sleep Lock** — `sleep_lock_screen.dart:89-90` memakai `BackdropFilter(ImageFilter.blur(sigmaX: 28, sigmaY: 28))` di atas gradient statis, dan seluruh layar rebuild tiap detik. Blur sigma besar adalah operasi GPU mahal, terutama untuk perangkat kelas menengah/bawah dan saat dinyalakan semalaman.
   - **Rekomendasi:** hapus `BackdropFilter` (efek visual bisa diganti gradient/overlay opacity statis) atau batasi ke area kecil; pisahkan bagian jam dari tree yang rebuild.

3. **Maskot beranimasi terus-menerus** — `lib/widgets/sleeply_mascot.dart:21-45` membuat `AnimationController` 4,8 detik dengan `..repeat()`, lalu `AnimatedBuilder` membangun ulang subtree setiap frame. Padahal perubahan visual hanya terjadi pada jendela kedip singkat (~4% siklus); sisanya statis. Maskot juga muncul di beberapa tempat (header, dashboard, splash/onboarding/auth).
   - **Dampak:** wake-up vsync 60 fps terus-menerus, termasuk saat tab lain aktif karena `IndexedStack` tidak mematikan ticker otomatis.
   - **Rekomendasi:** jadwalkan blink dengan timer/animasi singkat saat dibutuhkan (misal tiap 4–5 detik), hentikan ticker saat offscreen/background (`TickerMode`), dan bungkus dengan `RepaintBoundary`. Jika maskot statis di avatar, tidak perlu animasi.

4. **Sintesis WAV sinkron di main isolate** — `WavSynthesizer.buildAlarmToneWav()` dan `buildOfflineRelaxationWav()` (`lib/utils/wav_synthesizer.dart`) menghitung puluhan ribu sampel dengan loop Dart di UI isolate saat alarm/fallback diputar (`audio_service.dart`). File WAV juga ditulis ulang ke direktori temporary setiap pemutaran.
   - **Dampak:** potensi jank/delay saat alarm berbunyi—momen paling kritis—serta alokasi memori/list sampel besar.
   - **Rekomendasi:** bundel beberapa file audio pendek siap pakai (OGG/WAV) di aset, atau generate sekali di `Isolate.run`/`compute`, simpan ke cache, dan putar ulang file cache. Hindari regenerasi tiap trigger.

5. **Audio streaming tanpa cache & timer fade** — `SleepAudioService` memakai `just_audio` `setUrl` ke Jamendo tanpa cache audio; setiap pemutaran ulang memerlukan jaringan. Timer fade 100 ms memanggil `setVolume` bertahap (~16 panggilan dalam 1,6 detik) dan alarm memiliki timer repeat + safety 60 menit.
   - **Dampak:** konsumsi jaringan/radio dan baterai saat musik tidur diputar berjam-jam; pengalaman buruk saat sinyal lemah.
   - **Rekomendasi:** cache unduhan lagu yang dipilih (file lokal) agar loop tidak streaming ulang; gunakan langkah fade lebih sedikit (misal 200–250 ms) atau fade native; pastikan audio berhenti/beradaptasi dengan lifecycle dan fokus audio.

6. **Laporan Firestore mengambil seluruh riwayat tanpa batas** — `ReportProvider.loadReportData()` (`report_provider.dart:33-45`) memanggil `fetchAllHistoryForReport(uid)` yang menjalankan query seluruh koleksi `sleep_history`, lalu `LocalCacheService.saveHistory()` menulis ulang seluruh daftar sebagai satu string JSON ke SharedPreferences. Sebaliknya, `HistoryProvider` sudah benar memakai pagination `limit(8)`.
   - **Dampak:** makin banyak riwayat (bertahun-tahun), makin besar data yang diunduh, di-decode, disimpan di RAM, dan di-encode ulang ke platform channel; startup/laporan bisa tersendat.
   - **Rekomendasi:** query Firestore sesuai rentang periode laporan (`where('timestamp', >= start)` dan `<= end`, atau agregasi/precomputed summary); batasi cache lokal ke sejumlah record terbaru; pindahkan riwayat dari SharedPreferences ke SQLite/Drift/ObjectBox untuk operasi tambah/hapus inkremental.

7. **Cache offline Firestore tanpa batas** — `firebase_bootstrap.dart` mengatur `persistenceEnabled: true` dan `cacheSizeBytes: CACHE_SIZE_UNLIMITED`. Dalam jangka panjang cache disk bisa membengkak dan memperlambat pemeliharaan storage.
   - **Rekomendasi:** tetapkan batas cache wajar (misal 50–100 MB) atau kelola pembersihan berkala.

8. **Rescheduling semua notifikasi setiap perubahan** — `NotificationService.syncSchedulesNotifications()` membatalkan semua notifikasi terjadwal dengan iterasi `pendingNotificationRequests()` satu per satu, lalu menjadwalkan ulang seluruh jadwal × hari × (pengingat + alarm) secara berurutan dengan `await`. Perubahan kecil di satu jadwal memicu puluhan panggilan platform.
   - **Rekomendasi:** hanya sinkronkan jadwal yang berubah, gunakan ID tetap untuk pembatalan langsung, batch operasi, dan pertimbangkan satu notifikasi harian untuk jadwal dengan jam identik agar jumlah exact alarm berkurang.

9. **Pola UI ringan lainnya:** `Image.network` tanpa `cacheWidth/cacheHeight` pada avatar/cover; `ListView` non-builder di beberapa layar; Google Fonts fetch runtime saat pertama kali. Dampaknya lebih kecil, tetapi `cacheWidth`/`cacheHeight` dan `memCacheWidth` mudah diterapkan.

### 3.3 Performa & Beban Native Android (Kotlin)

1. **Receiver ganda untuk event layar** — `SleepLockEventReceiver` didaftarkan **dua kali**:
   - statis di `AndroidManifest.xml` dengan `exported="true"` untuk `USER_PRESENT` dan `SCREEN_ON`;
   - dinamis di dalam `SleepLockGuardService.registerLockEventReceiver()` dengan `Context.RECEIVER_EXPORTED`.

   Keduanya memanggil `SleepLockGuardService.bringSleepLockToFront()`. Debounce 350 ms mengurangi efeknya, tetapi tetap ada dua pengiriman event/wakeup untuk satu kejadian dan permukaan serangan `exported=true` tidak perlu.
   - **Rekomendasi:** pilih satu mekanisme (cukup receiver dinamis di service atau statis), set `exported="false"` bila memungkinkan untuk broadcast sistem internal, dan hindari registrasi dinamis ganda.

2. **Foreground Service `specialUse` + `START_STICKY`** — `SleepLockGuardService` berjalan selama sesi Sleep Lock dengan notifikasi ongoing, channel tambahan, dan fallback full-screen intent saat izin overlay belum ada. Ini memang fitur inti, bukan bug, tetapi berkontribusi pada baterai dan kewajiban kebijakan Play Store (`FOREGROUND_SERVICE_SPECIAL_USE`, `USE_FULL_SCREEN_INTENT`, `SYSTEM_ALERT_WINDOW`, `SCHEDULE_EXACT_ALARM`). Pastikan service benar-benar berhenti di semua jalur keluar sesi; saat ini penghentian bergantung pada pemanggilan `stop()` dari `MainActivity.applySleepLockState(false)`.

3. **`MainActivity` memakai API deprecated dan handler main thread** — `startActivityForResult`/`onActivityResult` sudah deprecated; `Handler.postDelayed` 160 ms untuk reassert lock dan 350 ms untuk hasil izin overlay. Beban CPU-nya kecil, tetapi sebaiknya migrasikan ke Activity Result API dan pastikan callback dibersihkan saat lifecycle berubah. Exception pada `startActivityForResult` untuk Device Admin belum dibungkus try/catch seperti overlay.

4. **Jumlah alarm/notifikasi tepat waktu** — satu jadwal dengan 7 hari aktif dan alarm bangun dapat membuat hingga 14 exact alarm mingguan (reminder + wake per hari). Mengurangi duplikasi jadwal/hari dan menggabungkan notifikasi yang jamnya sama akan mengurangi beban AlarmManager dan risiko pembatasan baterai Android.

---

## 4. Prioritas Rekomendasi (Dampak vs Usaha)

| Prioritas | Tindakan | Sasaran utama | Perkiraan dampak |
|---|---|---|---|
| **P0** | Rilis AAB atau `--split-per-abi` | Ukuran APK | **Sangat besar**: ~59 MiB → ~20–25 MiB per perangkat |
| **P0** | Perbaiki ticker 1 detik, persempit `watch`, lazy tab / `TickerMode`, hentikan timer saat background | CPU, baterai, jank | **Sangat besar**, terutama saat idle & Sleep Lock |
| **P0** | Hapus `BackdropFilter` sigma 28 layar penuh di Sleep Lock; isolasi widget jam | GPU, baterai | **Besar** saat sesi tidur berjam-jam |
| **P0** | Ubah maskot menjadi animasi blink event-driven & matikan offscreen | GPU, baterai | **Besar** di dashboard/header |
| **P1** | Pindahkan sintesis WAV ke isolate/cache atau bundel audio siap pakai | Respons alarm, RAM | **Besar** saat alarm/fallback |
| **P1** | Batasi query laporan Firestore per periode, batasi cache offline, migrasi riwayat dari SharedPreferences JSON ke SQLite/cache terbatas | Jaringan, RAM, storage | **Besar** seiring bertambahnya riwayat |
| **P1** | Cache audio lagu tidur yang dipilih / sediakan mode offline | Jaringan, baterai | **Sedang–besar** untuk sesi tidur semalaman |
| **P1** | Optimalkan sinkronisasi notifikasi agar hanya jadwal berubah yang dijadwalkan ulang | Jank saat simpan, AlarmManager | **Sedang** |
| **P2** | Aktifkan R8/minify/shrinkResources + release keystore; optimalkan ikon | Ukuran APK, kesiapan rilis | **Sedang** |
| **P2** | Hapus receiver ganda/`exported=true`, migrasi Activity Result API | Stabilitas, baterai, keamanan | **Sedang–kecil** |
| **P2** | Tambahkan `cacheWidth/cacheHeight` pada `Image.network`; pertimbangkan font lokal | Memori gambar, startup offline | **Kecil–sedang** |
| **P2** | Bersihkan nama/teks “iTunes/Openverse” menjadi Jamendo; berhenti membundel `.env` bila tak perlu | Maintainability & keamanan | Kecil untuk performa, besar untuk kualitas |

**Kesimpulan:** prioritas perbaikan ukuran APK adalah **splitting ABI/AAB** (bukan menghapus aset, karena `assets/` hanya 1,28 MB). Prioritas perbaikan RAM/CPU/baterai adalah **menghilangkan rebuild global tiap detik, blur layar penuh, animasi maskot tanpa henti, dan sintesis WAV di main isolate**, lalu **membatasi query Firestore/laporan serta cache audio**.
