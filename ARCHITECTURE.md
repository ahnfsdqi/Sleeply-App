# Sleeply - Rencana Arsitektur, Package, dan Struktur Folder

Dokumen ini merinci rancangan arsitektur **Sleeply** (Pengatur Jadwal Tidur & Pengunci Layar Otomatis) berbasis Flutter yang mereplikasi desain UI/UX, palet warna, tata letak, dan alur fitur dari `sleeply_prototype.html`.

---

## 1. Pola Arsitektur & Pemisahan Layer (Clean Separation)

Aplikasi menggunakan pola **Layered Architecture + ChangeNotifier State Management (`provider`)** dengan pemisahan tegas antara antarmuka (UI) dan logika bisnis:

1. **Presentation Layer (`lib/screens/`, `lib/widgets/`, `lib/theme/`)**
   - Bertanggung jawab merender widget, menangani interaksi sentuhan, animasi ringan, dan validasi tampilan responsif.
   - Tidak memanggil Firebase SDK, HTTP client, atau `MethodChannel` secara langsung; seluruh aksi dikirim ke `Provider`.
2. **State & Business Logic Layer (`lib/providers/`, `lib/utils/`)**
   - Mengelola state reaktif aplikasi (`AuthProvider`, `ScheduleProvider`, `HistoryProvider`, `ReportProvider`, `SleepSessionProvider`, `SettingsProvider`).
   - Menangani orkestrasi bisnis: pengecekan jadwal bertabrakan (BB-03), cutoff hari tidur 04:00 pagi (BB-02), batas target tidur 4-8 jam (BB-04), logika Math Unlock lembur < 60 menit vs bangun awal >= 60 menit (BB-05 & BB-11), dan guard laporan kosong (BB-10).
3. **Service Layer (`lib/services/`)**
   - `firebase_bootstrap.dart`: Inisialisasi `FirebaseCore` dengan fallback aman ke mode cache lokal bila file konfigurasi kredensial belum ditambahkan.
   - `auth_service.dart`: Integrasi `FirebaseAuth` (Email/Password & Google Sign-In via `google_sign_in`) + sinkronisasi sesi lokal.
   - `firestore_service.dart`: CRUD penuh koleksi `schedules` dan `sleep_history`, pagination `limit(8)` + `startAfterDocument`, serta aktivasi `Settings(persistenceEnabled: true)` untuk Firestore Offline Persistence.
   - `local_cache_service.dart`: Pembungkus `SharedPreferences` untuk caching offline jadwal, riwayat, pengaturan, preferensi iTunes, dan sesi Sleep Lock aktif (BB-07).
   - `itunes_service.dart`: Klien REST `http` ke `https://itunes.apple.com/search` (country=ID, media=music, entity=song) + caching metadata & timeout 3 detik.
   - `audio_service.dart`: Pemutaran pratinjau iTunes & musik tidur sekali putar (`LoopMode.off`) via `just_audio` dengan fade-in, generator audio relaksasi lokal WAV untuk fallback offline (BB-09), serta pembangkit nada alarm bangun yang loop terus-menerus sampai geseran **Slide to Unlock** diselesaikan (10 karakter nada).
   - `notification_service.dart`: Implementasi `flutter_local_notifications` + `timezone` untuk pengingat sebelum tidur (1-60 mnt) dan alarm bangun sekali pada jam bangun target.
   - `device_admin_service.dart`: `MethodChannel('id.ac.unida.sleeply/device_admin')` ke native Android `DevicePolicyManager` (`lockNow()`, `isAdminActive()`, `requestAdmin()`, `removeAdmin()`).
4. **Domain / Model Layer (`lib/models/`, `lib/utils/sleep_validators.dart`)**
   - Model immutable dengan serialisasi JSON & Firestore `Map<String, dynamic>`: `UserProfile`, `SleepSchedule`, `SleepRecord`, `ItunesTrack`, `WakeAlarmTone`, `AppSettings`, `ActiveSleepSession`.

---

## 2. Daftar Package (`pubspec.yaml`)

| Package | Fungsi Utama |
| :--- | :--- |
| `provider` | State management reaktif memisahkan UI dari business logic |
| `firebase_core` | Inisialisasi SDK Firebase |
| `firebase_auth` | Autentikasi Email/Password & Google Auth |
| `cloud_firestore` | Penyimpanan Cloud Firestore CRUD, pagination (`limit(8)`, `startAfterDocument`), dan Offline Persistence |
| `google_sign_in` | Alur login akun Google native |
| `shared_preferences` | Caching lokal data, preferensi tema/target, dan pemulihan sesi Sleep Lock (BB-07) |
| `http` | Request REST API ke iTunes Search API |
| `just_audio` | Pemutar audio preview iTunes, musik tidur sekali putar dengan fade-in, fallback relaksasi offline, dan nada alarm loop |
| `fl_chart` | Grafik batang interaktif durasi tidur pada halaman Laporan Tidur |
| `flutter_local_notifications` | Pengingat lokal sebelum tidur dan notifikasi alarm bangun |
| `timezone` | Penjadwalan notifikasi lokal presisi berdasarkan zona waktu perangkat |
| `google_fonts` | Tipografi `Plus Jakarta Sans` (Display) & `DM Sans` (Body) sesuai prototipe |
| `lucide_icons_flutter` | Ikon garis konsisten meniru set ikon Lucide pada prototipe |
| `image_picker` | Pemilihan foto profil dan wallpaper kustom layar Sleep Lock |
| `intl` | Pemformatan tanggal & hari berbahasa Indonesia (`id_ID`) |
| `path_provider` | Penyimpanan file audio WAV sintetis sementara untuk fallback offline & nada alarm |

---

## 3. Struktur Folder

```text
lib/
├── main.dart
├── app.dart
├── theme/
│   ├── sleeply_theme.dart        # Palet warna, tipografi, tema terang utama
│   └── sleeply_decorations.dart  # Dot-grid background painter, hard-shadow cards (1.5px ink + 3px offset)
├── models/
│   ├── user_profile.dart
│   ├── sleep_schedule.dart
│   ├── sleep_record.dart
│   ├── itunes_track.dart
│   ├── wake_alarm_tone.dart
│   ├── app_settings.dart
│   └── active_sleep_session.dart
├── utils/
│   ├── sleep_validators.dart     # Validasi form (BB-01), deteksi jadwal bertabrakan (BB-03), cutoff 04:00 (BB-02), batas 4-8 jam (BB-04)
│   ├── date_formatters.dart      # Pemformatan tanggal Indonesia & rentang periode laporan
│   └── wav_synthesizer.dart      # Pembangkit file WAV lokal (ambient chord offline & 10 nada alarm)
├── services/
│   ├── firebase_bootstrap.dart
│   ├── auth_service.dart
│   ├── firestore_service.dart
│   ├── local_cache_service.dart
│   ├── itunes_service.dart
│   ├── audio_service.dart
│   ├── notification_service.dart
│   └── device_admin_service.dart
├── providers/
│   ├── auth_provider.dart
│   ├── schedule_provider.dart
│   ├── history_provider.dart
│   ├── report_provider.dart
│   ├── settings_provider.dart
│   └── sleep_session_provider.dart
├── widgets/
│   ├── sleeply_card.dart         # RefCard & RefFrame (Blue/Purple) + Hard Shadow
│   ├── sleeply_button.dart       # Pill buttons >= 44px tap target + focus/hover/active states
│   ├── sleeply_mascot.dart       # CustomPainter maskot Sleeply dengan animasi kedip ringan
│   ├── floating_pill_nav.dart    # Floating 5-tab bottom navigation bar (#FF7043 & #FFC815)
│   ├── wheel_duration_picker.dart# Scroll wheel 4-8 jam (maks 08:00) & wheel kustom 1-60 menit
│   ├── report_bar_chart.dart     # Grafik batang interaktif fl_chart + garis target putus-putus
│   ├── state_placeholders.dart   # Empty, Loading, dan Error states yang informatif (R-27)
│   └── modals/
│       ├── sleep_music_picker_modal.dart
│       ├── wake_alarm_picker_modal.dart
│       ├── sleep_goal_modal.dart
│       ├── reminder_modal.dart   # Bottom sheet pengingat tidur (wheel 1-60 menit)
│       ├── report_period_modal.dart
│       ├── profile_edit_modal.dart
│       ├── device_admin_modal.dart
│       ├── math_unlock_modal.dart
│       └── confirm_dialog.dart
└── screens/
    ├── splash_screen.dart
    ├── onboarding_screen.dart
    ├── auth_screen.dart
    ├── main_shell_screen.dart
    ├── dashboard_screen.dart
    ├── schedule_list_screen.dart
    ├── schedule_form_screen.dart
    ├── history_screen.dart
    ├── report_screen.dart
    ├── settings_screen.dart
    ├── sleep_lock_screen.dart
    └── wake_alarm_screen.dart
android/
└── app/src/main/
    ├── AndroidManifest.xml       # Izin BIND_DEVICE_ADMIN, SCHEDULE_EXACT_ALARM, POST_NOTIFICATIONS, WAKE_LOCK
    ├── res/xml/device_admin_policies.xml
    └── kotlin/id/ac/unida/sleeply/sleeply/
        ├── MainActivity.kt       # MethodChannel id.ac.unida.sleeply/device_admin
        └── SleeplyDeviceAdminReceiver.kt
test/
├── unit/
│   ├── sleep_validators_test.dart # Pengujian seluruh 11 edge cases & aturan validasi
│   └── report_stats_test.dart     # Pengujian guard clause 0 data & agregasi laporan
└── widget/
    └── sleeply_navigation_test.dart
```

---

## 4. Pemetaan 11 Skenario Edge Case (BB-01 s/d BB-11)

1. **BB-01**: Validasi input kosong/tidak valid pada Form Auth, Edit Profil, dan Tambah/Edit Jadwal.
2. **BB-02**: Aturan cutoff hari tidur jam 04:00 pagi (`00:00 - 03:59` dihitung masuk tanggal malam sebelumnya).
3. **BB-03**: Deteksi jadwal bertabrakan (*overlap*) lintas tengah malam sebelum menyimpan atau mengaktifkan jadwal.
4. **BB-04**: Batas target durasi tidur 4-8 jam (maksimal `08:00`; bila jam = 8, menit otomatis terkunci di `00`).
5. **BB-05**: Math Unlock kondisi lembur (`< 60 menit` berjalan): pilihan **Tunda 60 Menit** atau **Batalkan Sesi (0j 0m)** dengan badge merah *Dibatalkan*.
6. **BB-06**: Alarm bangun berbunyi sekali pada jam bangun target sampai pengguna menyelesaikan **Slide to Unlock** di layar penuh `WakeAlarmScreen`; sesi tidur dicatat lalu pengguna kembali ke Dashboard.
7. **BB-07**: Pemulihan sesi Sleep Lock aktif dari cache lokal saat aplikasi dibuka ulang setelah *process kill*.
8. **BB-08**: Pengecekan izin Android `DevicePolicyManager` sebelum Sleep Lock dimulai; bila nonaktif, tampilkan dialog izin dan lanjutkan otomatis setelah disetujui.
9. **BB-09**: Fallback audio relaksasi lokal otomatis saat offline, iTunes Search API timeout (> 3 detik), atau preview gagal diputar.
10. **BB-10**: Guard clause Laporan Tidur kosong (`0 data` -> tampilkan `0j 0m` dan `0% (0 / 0)` tanpa error `NaN` atau pembagian nol).
11. **BB-11**: Math Unlock kondisi bangun lebih awal (`>= 60 menit` berjalan): pilihan **Akhiri & Simpan Sesi Tidur** atau **Koreksi Jam Mulai** dengan pratinjau durasi real-time.
