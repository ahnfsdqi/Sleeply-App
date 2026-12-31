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
            SleepLockAlarmScheduler.ACTION_BEDTIME_ALARM -> {
                val scheduleId =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_ID)
                val scheduleTitle =
                    intent.getStringExtra(SleepLockAlarmScheduler.EXTRA_SCHEDULE_TITLE)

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
                // tanpa memanggil DevicePolicyManager.lockNow().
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

                // 1) Akhiri status Sleep Lock native dan hentikan penjaga layar.
                SleepLockGuardService.persistActive(context, false)
                SleepLockGuardService.stop(context)

                // 2) Lepaskan mode kiosk (stopLockTask) saat alarm bangun tiba.
                MainActivity.stopKioskFromAnywhere()

                // 3) Tampilkan notifikasi full-screen dan tarik MainActivity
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
