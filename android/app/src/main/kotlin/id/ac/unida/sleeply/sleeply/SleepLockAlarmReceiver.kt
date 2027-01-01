package id.ac.unida.sleeply.sleeply

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Menerima alarm jam tidur dari AlarmManager (serta boot/update aplikasi).
 * Saat alarm berbunyi: aktifkan status Sleep Lock native, jalankan foreground
 * guard service, langsung tampilkan MainActivity ke SleepLockScreen ("Sleep
 * Well") tanpa mematikan layar, lalu jadwalkan alarm berikutnya agar rantai
 * jadwal tetap berjalan tanpa membuka aplikasi.
 */
class SleepLockAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        when (action) {
            SleepLockAlarmScheduler.ACTION_BEDTIME_REMINDER -> {
                val scheduleId =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID)
                val scheduleTitle =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE)
                val bedtime = intent.getStringExtra(
                    SleepLockAlarmScheduler.EXTRA_BEDTIME
                ) ?: SleepLockAlarmScheduler.readStoredBedtime(context, scheduleId)
                val reminderMinutes = intent.getIntExtra(
                    SleepLockAlarmScheduler.EXTRA_REMINDER_MINUTES,
                    SleepLockAlarmScheduler.readStoredReminderMinutes(context)
                )
                val now = System.currentTimeMillis()
                val message = SleepLockGuardService.showBedtimeReminderAlert(
                    context,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle,
                    reminderMinutes = reminderMinutes,
                    bedtime = bedtime
                )
                val logData = SleepLockGuardService.recordBedtimeReminderLog(
                    context,
                    scheduleId = scheduleId,
                    reminderMinutes = reminderMinutes,
                    bedtime = bedtime,
                    message = message,
                    timestampMs = now
                )
                MainActivity.dispatchBedtimeReminderLogged(logData)
                // Siapkan pengingat & alarm tidur untuk jadwal berikutnya.
                SleepLockAlarmScheduler.rescheduleAll(context)
            }

            SleepLockAlarmScheduler.ACTION_BEDTIME_ALARM -> {
                val scheduleId =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID)
                val scheduleTitle =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE)

                // 0) Jadwal tidur baru dimulai: bersihkan total sisa sesi &
                //    pending dari jadwal sebelumnya agar jam mulai tidak
                //    menyisakan session_start_time lama.
                SleepLockGuardService.clearTrackingState(context)

                // 1) Tandai sesi Sleep Lock aktif sebelum service/activity dimulai.
                SleepLockGuardService.persistActive(context, true)

                // 2) Jalankan penjaga Sleep Lock sebagai foreground service.
                SleepLockGuardService.start(context)

                // 3) Notifikasi full-screen sebagai jalur cadangan bila izin
                // overlay belum diberikan.
                SleepLockGuardService.showFullScreenAlert(
                    context,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle
                )

                // 4) Langsung startActivity ke MainActivity dengan route
                // SleepLockScreen ("Sleep Well") di atas layar yang sedang aktif
                // tanpa mengunci paksa layar.
                SleepLockGuardService.bringSleepLockToFront(
                    context,
                    ignoreDebounce = true,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle
                )

                // Siapkan alarm untuk jadwal berikutnya.
                SleepLockAlarmScheduler.rescheduleAll(context)
            }

            SleepLockAlarmScheduler.ACTION_WAKE_ALARM -> {
                val scheduleId =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID)
                val scheduleTitle =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE)
                val now = System.currentTimeMillis()

                // 1) Pindahkan sesi tidur menjadi pending (BELUM ditutup).
                //    Waktu selesai tidur baru dicatat saat HP dibuka.
                val snapshot =
                    SleepLockGuardService.promoteSessionToPending(context, now)

                // 2) Akhiri status Sleep Lock native, hentikan penjaga layar,
                //    lepaskan kiosk, dan hapus notifikasi Sleep Lock.
                SleepLockGuardService.persistActive(context, false)
                SleepLockGuardService.stop(context)
                MainActivity.stopKioskFromAnywhere()
                SleepLockGuardService.clearSleepAlertNotification(context)

                // Tanpa sesi aktif/pending (mis. alarm basi setelah sesi
                // sudah ditutup): jangan picu alarm atau buka layar alarm.
                if (snapshot == null) {
                    SleepLockGuardService.clearWakeAlertNotification(context)
                    return
                }

                // 3) Batasi alarm sesuai repeat/snooze:
                //    batas = wakeTarget + repeatCount * snoozeInterval.
                //    Bila sudah terlewat, JANGAN bunyikan alarm atau tampilkan
                //    layar alarm/lockscreen lagi; selesaikan sesi pending
                //    dengan waktu sekarang dan tampilkan ringkasan saja.
                val limitMs =
                    (snapshot["wakeLimitMs"] as? Number)?.toLong() ?: 0L
                val withinWindow = limitMs <= 0L || now <= limitMs
                if (!withinWindow) {
                    SleepLockGuardService.clearWakeAlertNotification(context)
                    SleepLockGuardService.markUserPresentIfPending(context, now)
                    SleepLockGuardService.bringWakeSummaryToFront(context)
                    return
                }

                // 4) Tampilkan notifikasi full-screen dan tarik MainActivity
                //    ke depan dengan route alarm bangun agar Flutter keluar
                //    dari SleepLockScreen ke Dashboard + memutar nada alarm.
                SleepLockGuardService.showWakeAlarmAlert(
                    context,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle
                )
                SleepLockGuardService.bringWakeAlarmToFront(
                    context,
                    scheduleId = scheduleId,
                    scheduleTitle = scheduleTitle
                )
            }

            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> {
                SleepLockAlarmScheduler.rescheduleAll(context)
            }
        }
    }
}
