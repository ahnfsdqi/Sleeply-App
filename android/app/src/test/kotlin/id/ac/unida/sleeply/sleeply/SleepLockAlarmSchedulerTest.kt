package id.ac.unida.sleeply.sleeply

import java.util.Calendar
import java.util.TimeZone
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

/**
 * Pembuktian perhitungan jadwal pengingat & jam tidur native tanpa Android:
 * - nextTriggerAt: jam tidur tepat detik ke-00 pada hari aktif berikutnya.
 * - nextReminderTriggerAt: `bedtime - reminderMinutes`, ikut hari waktu tidur
 *   meski pengingat jatuh sehari sebelumnya (jadwal lewat tengah malam).
 */
class SleepLockAlarmSchedulerTest {
    private lateinit var previousTimeZone: TimeZone

    @Before
    fun setUp() {
        previousTimeZone = TimeZone.getDefault()
        TimeZone.setDefault(TimeZone.getTimeZone("Asia/Jakarta"))
    }

    @After
    fun tearDown() {
        TimeZone.setDefault(previousTimeZone)
    }

    private fun ms(
        year: Int,
        month: Int,
        day: Int,
        hour: Int,
        minute: Int,
        second: Int = 0,
        millis: Int = 0
    ): Long {
        return Calendar.getInstance().apply {
            set(year, month - 1, day, hour, minute, second)
            set(Calendar.MILLISECOND, millis)
        }.timeInMillis
    }

    private fun spec(
        bedtime: String,
        days: List<String> = listOf("Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min")
    ) = SleepLockAlarmScheduler.ScheduleSpec(
        id = "sch-1",
        label = "Jadwal Uji",
        bedtime = bedtime,
        days = days,
        active = true
    )

    // ---------------------------------------------------------------
    // nextTriggerAt (alarm jam tidur)
    // ---------------------------------------------------------------

    @Test
    fun bedtimeHariIniYangMasihDiDepanDipakaiPadaHariYangSama() {
        // Senin 5 Jan 2026 20:00, tidur 22:30 → Senin 22:30:00.000
        val now = ms(2026, 1, 5, 20, 0)
        val trigger = SleepLockAlarmScheduler.nextTriggerAt(
            spec("22:30", listOf("Sen")),
            now
        )
        assertEquals(ms(2026, 1, 5, 22, 30), trigger)
    }

    @Test
    fun bedtimeHariIniYangSudahLewatDilewatiKeMingguBerikutnya() {
        // Senin 08:00, jadwal Senin 07:00 sudah lewat → Senin depan 07:00
        val now = ms(2026, 1, 5, 8, 0)
        val trigger = SleepLockAlarmScheduler.nextTriggerAt(
            spec("07:00", listOf("Sen")),
            now
        )
        assertEquals(ms(2026, 1, 12, 7, 0), trigger)
    }

    @Test
    fun bedtimeTepatSekarangTidakMemicuTibaTiba() {
        val now = ms(2026, 1, 5, 22, 30)
        val trigger = SleepLockAlarmScheduler.nextTriggerAt(
            spec("22:30", listOf("Sen")),
            now
        )
        assertEquals(ms(2026, 1, 12, 22, 30), trigger)
    }

    @Test
    fun hanyaHariAktifYangDipilih() {
        // Rabu 7 Jan 2026 10:00, hari aktif Jumat 22:00 → Jumat 9 Jan 22:00
        val now = ms(2026, 1, 7, 10, 0)
        val trigger = SleepLockAlarmScheduler.nextTriggerAt(
            spec("22:00", listOf("Jum")),
            now
        )
        assertEquals(ms(2026, 1, 9, 22, 0), trigger)
    }

    @Test
    fun daftarHariKosongBerartiSetiapHari() {
        val now = ms(2026, 1, 5, 21, 0)
        val trigger = SleepLockAlarmScheduler.nextTriggerAt(
            spec("23:15", emptyList()),
            now
        )
        assertEquals(ms(2026, 1, 5, 23, 15), trigger)
    }

    @Test
    fun jadwalSiangTigaPuluhLimaEmpatPuluhLimaDenganPengingatDuaMenitTepatDetikNol() {
        // Contoh: jadwal 13:45-13:50, pengingat 2 menit → 13:43:00.000.
        val now = ms(2026, 1, 5, 13, 0)
        val spec = spec("13:45", listOf("Sen"))
        assertEquals(
            ms(2026, 1, 5, 13, 43, 0, 0),
            SleepLockAlarmScheduler.nextReminderTriggerAt(spec, now, 2)
        )
        assertEquals(
            ms(2026, 1, 5, 13, 45, 0, 0),
            SleepLockAlarmScheduler.nextTriggerAt(spec, now)
        )
    }

    @Test
    fun labelHariLengkapTetapDikenaliSesuaiHariAktif() {
        // Rabu 7 Jan 2026 10:00; jadwal hari "Jumat" 22:00.
        val now = ms(2026, 1, 7, 10, 0)
        val spec = spec("22:00", listOf("Jumat"))
        assertEquals(
            ms(2026, 1, 9, 22, 0, 0, 0),
            SleepLockAlarmScheduler.nextTriggerAt(spec, now)
        )
        assertEquals(
            ms(2026, 1, 9, 21, 45, 0, 0),
            SleepLockAlarmScheduler.nextReminderTriggerAt(spec, now, 15)
        )
    }

    @Test
    fun formatBedtimeTidakValidMenghasilkanNull() {
        val now = ms(2026, 1, 5, 20, 0)
        assertNull(SleepLockAlarmScheduler.nextTriggerAt(spec("25:00"), now))
        assertNull(SleepLockAlarmScheduler.nextTriggerAt(spec("22:60"), now))
        assertNull(SleepLockAlarmScheduler.nextTriggerAt(spec("abc"), now))
    }

    // ---------------------------------------------------------------
    // nextReminderTriggerAt (pengingat X menit sebelum tidur)
    // ---------------------------------------------------------------

    @Test
    fun pengingatDihitungTepatXMenitSebelumJamTidur() {
        // Senin 10:00, tidur 22:30, pengingat 30 menit → Senin 22:00
        val now = ms(2026, 1, 5, 10, 0)
        val reminder = SleepLockAlarmScheduler.nextReminderTriggerAt(
            spec("22:30", listOf("Sen")),
            now,
            30
        )
        assertEquals(ms(2026, 1, 5, 22, 0), reminder)
    }

    @Test
    fun pengingatLewatTengahMalamMemakaiHariWaktuTidur() {
        // Minggu 4 Jan 2026 20:00; jadwal Senin 00:05; pengingat 15 menit
        // → Minggu 23:50 (hari waktu tidur tetap Senin).
        val now = ms(2026, 1, 4, 20, 0)
        val reminder = SleepLockAlarmScheduler.nextReminderTriggerAt(
            spec("00:05", listOf("Sen")),
            now,
            15
        )
        assertEquals(ms(2026, 1, 4, 23, 50), reminder)
    }

    @Test
    fun pengingatLewatTengahMalamYangSudahLewatDilewatiSeminggu() {
        // Minggu 4 Jan 2026 23:55; pengingat Senin 00:05-15m = Minggu 23:50
        // sudah lewat → Minggu berikutnya 11 Jan 23:50.
        val now = ms(2026, 1, 4, 23, 55)
        val reminder = SleepLockAlarmScheduler.nextReminderTriggerAt(
            spec("00:05", listOf("Sen")),
            now,
            15
        )
        assertEquals(ms(2026, 1, 11, 23, 50), reminder)
    }

    @Test
    fun pengingatTepatPadaWaktunyaMenjadwalkanMingguBerikutnya() {
        // Tepat saat pengingat berbunyi (Minggu 23:50), penjadwalan ulang
        // oleh receiver harus tetap menemukan kemunculan Senin berikutnya.
        val now = ms(2026, 1, 4, 23, 50)
        val reminder = SleepLockAlarmScheduler.nextReminderTriggerAt(
            spec("00:05", listOf("Sen")),
            now,
            15
        )
        assertEquals(ms(2026, 1, 11, 23, 50), reminder)
    }

    @Test
    fun pengingatLebihPanjangDariSisaWaktuTetapHariSebelumnya() {
        // Minggu 23:00, tidur Senin 00:05, pengingat 30 menit → Minggu 23:35
        val now = ms(2026, 1, 4, 23, 0)
        val reminder = SleepLockAlarmScheduler.nextReminderTriggerAt(
            spec("00:05", listOf("Sen")),
            now,
            30
        )
        assertEquals(ms(2026, 1, 4, 23, 35), reminder)
    }

    @Test
    fun pengingatNolAtauNegatifTidakDijadwalkan() {
        val now = ms(2026, 1, 5, 10, 0)
        assertNull(
            SleepLockAlarmScheduler.nextReminderTriggerAt(
                spec("22:30"),
                now,
                0
            )
        )
        assertNull(
            SleepLockAlarmScheduler.nextReminderTriggerAt(
                spec("22:30"),
                now,
                -15
            )
        )
    }

    @Test
    fun pengingatDenganHariKosongBerartiSetiapHari() {
        val now = ms(2026, 1, 5, 23, 0)
        val reminder = SleepLockAlarmScheduler.nextReminderTriggerAt(
            spec("23:30", emptyList()),
            now,
            15
        )
        assertEquals(ms(2026, 1, 5, 23, 15), reminder)
    }

    @Test
    fun pengingatDenganFormatJamTidakValidMenghasilkanNull() {
        val now = ms(2026, 1, 5, 10, 0)
        assertNull(
            SleepLockAlarmScheduler.nextReminderTriggerAt(
                spec("24:00"),
                now,
                15
            )
        )
        assertNull(
            SleepLockAlarmScheduler.nextReminderTriggerAt(
                spec("22", listOf("Sen")),
                now,
                15
            )
        )
    }
}
